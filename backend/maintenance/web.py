from urllib.parse import urlencode

from django.conf import settings
from django.contrib import messages
from django.contrib.auth import logout
from django.contrib.auth.decorators import login_required
from django.contrib.auth.views import LoginView
from django.core.exceptions import ValidationError
from django.core.paginator import Paginator
from django.db import transaction
from django.db.models import Count, Prefetch, Q
from django.http import FileResponse, Http404, HttpResponseForbidden
from django.shortcuts import get_object_or_404, redirect, render
from django.urls import reverse, reverse_lazy
from django.views.decorators.cache import never_cache
from django.views.decorators.http import require_POST, require_safe

from accounts.models import User
from notifications.services import notify_assignment

from .forms import AssignmentForm, StatusForm, WebLoginForm
from .models import Assignment, Attachment, MaintenanceRequest, StatusHistory
from .services import STATUS_TRANSITIONS, transition_request


ASSIGNABLE_STATUSES = {
    MaintenanceRequest.Status.UNDER_REVIEW,
    MaintenanceRequest.Status.ASSIGNED,
    MaintenanceRequest.Status.ON_HOLD,
}


def queue_parameters(query):
    return {key: query[key] for key in ('q', 'status', 'page') if query.get(key)}


def login_entry(request):
    if request.user.is_authenticated and request.user.role == User.Role.MAINTENANCE_ADMINISTRATOR:
        return redirect('web-dashboard')
    return redirect('web-login')


class WebLoginView(LoginView):
    template_name = 'admin/login.html'
    authentication_form = WebLoginForm
    next_page = 'web-dashboard'
    extra_context = {'app_path': reverse_lazy('web-login')}

    def get_redirect_url(self):
        return ''

    def get_context_data(self, **kwargs):
        context = super().get_context_data(**kwargs)
        if getattr(settings, 'CAMPUSCARE_REVIEW_DEMO', False):
            context.update(
                demo_accounts=getattr(settings, 'CAMPUSCARE_PUBLIC_DEMO_ACCOUNTS', {}),
                demo_password=getattr(settings, 'CAMPUSCARE_PUBLIC_DEMO_PASSWORD', ''),
                demo_apk_url=getattr(settings, 'CAMPUSCARE_DEMO_APK_URL', ''),
            )
        return context


@require_POST
@login_required
def logout_view(request):
    logout(request)
    return redirect('web-login')


def administrator_required(view):
    @login_required
    def wrapped(request, *args, **kwargs):
        if request.user.role != User.Role.MAINTENANCE_ADMINISTRATOR:
            return HttpResponseForbidden('Maintenance Administrator access required.')
        return view(request, *args, **kwargs)
    return wrapped


@administrator_required
def dashboard(request):
    counts = dict(
        MaintenanceRequest.objects.order_by().values_list('status').annotate(total=Count('id'))
    )
    recent = MaintenanceRequest.objects.select_related('facility__building').order_by('-created_at')[:8]
    return render(request, 'maintenance/dashboard.html', {
        'total': sum(counts.values()),
        'submitted': counts.get(MaintenanceRequest.Status.SUBMITTED, 0),
        'under_review': counts.get(MaintenanceRequest.Status.UNDER_REVIEW, 0),
        'in_progress': counts.get(MaintenanceRequest.Status.IN_PROGRESS, 0),
        'resolved': counts.get(MaintenanceRequest.Status.RESOLVED, 0),
        'recent': recent,
    })


@administrator_required
def request_list(request):
    requests = MaintenanceRequest.objects.select_related(
        'requester__profile_photo', 'facility__building'
    ).defer('requester__profile_photo__jpeg').order_by('-created_at')
    selected_status = request.GET.get('status', '')
    search = request.GET.get('q', '').strip()
    if selected_status in MaintenanceRequest.Status.values:
        requests = requests.filter(status=selected_status)
    if search:
        requests = requests.filter(
            Q(reference_number__icontains=search)
            | Q(title__icontains=search)
            | Q(facility__name__icontains=search)
        )
    page_obj = Paginator(requests, 10).get_page(request.GET.get('page'))
    query_params = queue_parameters(request.GET)
    if 'page' in query_params:
        query_params['page'] = page_obj.number
    detail_query = urlencode(query_params)
    query_params.pop('page', None)
    return render(request, 'maintenance/request_list.html', {
        'requests': page_obj.object_list,
        'page_obj': page_obj,
        'query_string': urlencode(query_params),
        'detail_query': detail_query,
        'statuses': MaintenanceRequest.Status.choices,
        'selected_status': selected_status,
        'search': search,
    })


@administrator_required
def request_detail(request, pk):
    return render_request_detail(request, pk)


def render_request_detail(request, pk, *, assignment_form=None, status_form=None, cancellation_form=None):
    maintenance_request = get_object_or_404(
        MaintenanceRequest.objects.select_related(
            'requester__profile_photo', 'facility', 'facility__building', 'category'
        ).defer(
            'requester__profile_photo__jpeg'
        ).prefetch_related(
            Prefetch(
                'assignments', to_attr='active_assignments',
                queryset=Assignment.objects.filter(is_active=True).select_related(
                    'technician__profile_photo'
                ).defer('technician__profile_photo__jpeg'),
            ),
            Prefetch(
                'status_history',
                queryset=StatusHistory.objects.select_related('changed_by').order_by('-changed_at', '-pk'),
            ),
        ),
        pk=pk,
    )
    allowed_statuses = STATUS_TRANSITIONS[maintenance_request.status]
    cancelled = MaintenanceRequest.Status.CANCELLED
    has_errors = any(form is not None for form in (assignment_form, status_form, cancellation_form))
    if assignment_form is None:
        assignment_form = AssignmentForm(auto_id='assignment-%s')
    if status_form is None:
        status_form = StatusForm(allowed=allowed_statuses - {cancelled}, auto_id='status-%s')
    else:
        status_form.set_allowed_statuses(allowed_statuses - {cancelled})
    if cancellation_form is None:
        cancellation_form = StatusForm(allowed={cancelled}, auto_id='cancellation-%s')
    queue_state = queue_parameters(request.GET)
    return render(request, 'maintenance/request_detail.html', {
        'item': maintenance_request,
        'can_assign': maintenance_request.status in ASSIGNABLE_STATUSES,
        'can_cancel': cancelled in allowed_statuses,
        'assignment_form': assignment_form,
        'status_form': status_form,
        'cancellation_form': cancellation_form,
        'back_url': reverse('web-request-list', query=queue_state),
        'assignment_url': reverse('web-request-assign', args=[pk], query=queue_state),
        'status_url': reverse('web-request-status', args=[pk], query=queue_state),
    }, status=400 if has_errors else 200)


@never_cache
@require_safe
@administrator_required
def download_attachment(request, pk, attachment_id):
    attachment = get_object_or_404(Attachment, pk=attachment_id, request_id=pk)
    if not attachment.file:
        raise Http404('Attachment file is unavailable.')
    try:
        file = attachment.file.open('rb')
    except FileNotFoundError as error:
        raise Http404('Attachment file is unavailable.') from error
    return FileResponse(file, as_attachment=True)


@require_POST
@administrator_required
def assign_request(request, pk):
    form = AssignmentForm(request.POST, auto_id='assignment-%s')
    if not form.is_valid():
        return render_request_detail(request, pk, assignment_form=form)
    try:
        with transaction.atomic():
            locked = get_object_or_404(MaintenanceRequest.objects.select_for_update(), pk=pk)
            if locked.status not in ASSIGNABLE_STATUSES:
                raise ValidationError('This request cannot be assigned in its current status.')
            Assignment.objects.filter(request=locked, is_active=True).update(is_active=False)
            assignment = Assignment.objects.create(
                request=locked,
                technician=form.cleaned_data['technician'],
                assigned_by=request.user,
                notes=form.cleaned_data['notes'],
            )
            notify_assignment(assignment)
            if locked.status == MaintenanceRequest.Status.UNDER_REVIEW:
                transition_request(locked, MaintenanceRequest.Status.ASSIGNED, request.user)
    except ValidationError as error:
        form.add_error(None, error.messages[0])
        return render_request_detail(request, pk, assignment_form=form)
    messages.success(request, 'Technician assigned.')
    return redirect(reverse('web-request-detail', args=[pk], query=queue_parameters(request.GET)))


@require_POST
@administrator_required
def change_status(request, pk):
    maintenance_request = get_object_or_404(MaintenanceRequest, pk=pk)
    is_cancellation = request.POST.get('status') == MaintenanceRequest.Status.CANCELLED
    form = StatusForm(
        request.POST, allowed=STATUS_TRANSITIONS[maintenance_request.status],
        auto_id='cancellation-%s' if is_cancellation else 'status-%s',
    )
    if form.is_valid():
        try:
            transition_request(
                maintenance_request, form.cleaned_data['status'], request.user, form.cleaned_data['notes'],
            )
        except ValidationError:
            form.add_error('status', 'The request status changed. Review the current status and try again.')
        else:
            if is_cancellation:
                message = f'Request {maintenance_request.reference_number} cancelled.'
            else:
                message = 'Request status updated.'
            messages.success(request, message)
            return redirect(reverse('web-request-detail', args=[pk], query=queue_parameters(request.GET)))

    if is_cancellation:
        return render_request_detail(request, pk, cancellation_form=form)
    return render_request_detail(request, pk, status_form=form)

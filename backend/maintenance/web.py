from django.contrib import messages
from django.contrib.auth.decorators import login_required
from django.contrib.auth.views import redirect_to_login
from django.core.exceptions import ValidationError
from django.db import transaction
from django.db.models import Count, Q
from django.http import HttpResponseForbidden
from django.shortcuts import get_object_or_404, redirect, render
from django.urls import reverse
from django.views.decorators.http import require_POST
from django.core.paginator import Paginator

from accounts.models import User

from .forms import AssignmentForm, StatusForm
from .models import Assignment, MaintenanceRequest
from .services import STATUS_TRANSITIONS, transition_request


def login_entry(request):
    return redirect_to_login(reverse('web-dashboard'), login_url=reverse('admin:login'))


def administrator_required(view):
    @login_required
    def wrapped(request, *args, **kwargs):
        if request.user.role != User.Role.MAINTENANCE_ADMINISTRATOR:
            return HttpResponseForbidden('Maintenance Administrator access required.')
        return view(request, *args, **kwargs)
    return wrapped


@administrator_required
def dashboard(request):
    counts = dict(MaintenanceRequest.objects.values_list('status').annotate(total=Count('id')))
    recent = MaintenanceRequest.objects.select_related('requester', 'facility').order_by('-created_at')[:8]
    return render(request, 'maintenance/dashboard.html', {
        'total': MaintenanceRequest.objects.count(),
        'submitted': counts.get(MaintenanceRequest.Status.SUBMITTED, 0),
        'under_review': counts.get(MaintenanceRequest.Status.UNDER_REVIEW, 0),
        'in_progress': counts.get(MaintenanceRequest.Status.IN_PROGRESS, 0),
        'resolved': counts.get(MaintenanceRequest.Status.RESOLVED, 0),
        'recent': recent,
    })


@administrator_required
def request_list(request):
    requests = MaintenanceRequest.objects.select_related(
        'requester', 'facility', 'facility__building', 'category'
    ).order_by('-created_at')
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
    query_params = request.GET.copy()
    query_params.pop('page', None)
    page_obj = Paginator(requests, 10).get_page(request.GET.get('page'))
    return render(request, 'maintenance/request_list.html', {
        'requests': page_obj.object_list,
        'page_obj': page_obj,
        'query_string': query_params.urlencode(),
        'statuses': MaintenanceRequest.Status.choices,
        'selected_status': selected_status,
        'search': search,
    })


@administrator_required
def request_detail(request, pk):
    maintenance_request = get_object_or_404(
        MaintenanceRequest.objects.select_related(
            'requester', 'facility', 'facility__building', 'category'
        ).prefetch_related('assignments__technician', 'status_history__changed_by'),
        pk=pk,
    )
    return render(request, 'maintenance/request_detail.html', {
        'item': maintenance_request,
        'assignment_form': AssignmentForm(),
        'status_form': StatusForm(allowed=STATUS_TRANSITIONS[maintenance_request.status]),
    })


@require_POST
@administrator_required
def assign_request(request, pk):
    maintenance_request = get_object_or_404(MaintenanceRequest, pk=pk)
    form = AssignmentForm(request.POST)
    if not form.is_valid():
        messages.error(request, 'Select an active technician and try again.')
        return redirect('web-request-detail', pk=pk)
    with transaction.atomic():
        locked = MaintenanceRequest.objects.select_for_update().get(pk=pk)
        if locked.status not in {
            MaintenanceRequest.Status.UNDER_REVIEW,
            MaintenanceRequest.Status.ASSIGNED,
            MaintenanceRequest.Status.ON_HOLD,
        }:
            messages.error(request, 'This request cannot be assigned in its current status.')
            return redirect('web-request-detail', pk=pk)
        Assignment.objects.filter(request=locked, is_active=True).update(is_active=False)
        Assignment.objects.create(
            request=locked,
            technician=form.cleaned_data['technician'],
            assigned_by=request.user,
            notes=form.cleaned_data['notes'],
        )
        if locked.status == MaintenanceRequest.Status.UNDER_REVIEW:
            transition_request(locked, MaintenanceRequest.Status.ASSIGNED, request.user)
    messages.success(request, 'Technician assigned.')
    return redirect('web-request-detail', pk=pk)


@require_POST
@administrator_required
def change_status(request, pk):
    maintenance_request = get_object_or_404(MaintenanceRequest, pk=pk)
    form = StatusForm(request.POST, allowed=STATUS_TRANSITIONS[maintenance_request.status])
    if not form.is_valid():
        messages.error(request, 'Select an available status and try again.')
        return redirect('web-request-detail', pk=pk)
    try:
        transition_request(
            maintenance_request,
            form.cleaned_data['status'],
            request.user,
            form.cleaned_data['notes'],
        )
    except ValidationError:
        messages.error(request, 'The request status changed. Refresh and try again.')
        return redirect('web-request-detail', pk=pk)
    messages.success(request, 'Request status updated.')
    return redirect('web-request-detail', pk=pk)

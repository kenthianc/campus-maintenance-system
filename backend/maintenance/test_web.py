from io import BytesIO
from pathlib import PurePosixPath
from tempfile import TemporaryDirectory

from PIL import Image
from django.conf import settings
from django.contrib.auth.models import Permission
from django.core.files.uploadedfile import SimpleUploadedFile
from django.test import Client, RequestFactory, TestCase, override_settings
from django.urls import reverse
from django.utils.html import escape

from accounts.models import ProfilePhoto, User
from facilities.models import Building, Facility, ServiceCategory
from maintenance.models import Assignment, Attachment, MaintenanceRequest, StatusHistory
from maintenance.web import dashboard, request_list
from notifications.models import Notification


class AdministratorWebTests(TestCase):
    @classmethod
    def setUpTestData(cls):
        cls.admin = User.objects.create_user(
            username='web.admin', password='Test-password-123!',
            role=User.Role.MAINTENANCE_ADMINISTRATOR,
        )
        cls.requester = User.objects.create_user(
            username='web.requester', password='Test-password-123!', role=User.Role.REQUESTER,
        )
        cls.technician = User.objects.create_user(
            username='web.technician', password='Test-password-123!', role=User.Role.TECHNICIAN,
        )
        building = Building.objects.create(code='WEB', name='Web Building')
        facility = Facility.objects.create(building=building, code='101', name='Room 101')
        category = ServiceCategory.objects.create(name='Electrical')
        cls.item = MaintenanceRequest.objects.create(
            requester=cls.requester, facility=facility, category=category,
            title='Broken light', description='The ceiling light does not work.',
            status=MaintenanceRequest.Status.UNDER_REVIEW,
        )

    def test_dashboard_requires_administrator(self):
        url = reverse('web-dashboard')
        self.assertEqual(self.client.get(url).status_code, 302)
        self.client.force_login(self.requester)
        self.assertEqual(self.client.get(url).status_code, 403)
        self.client.force_login(self.admin)
        response = self.client.get(url)
        self.assertEqual(response.status_code, 200)
        self.assertContains(response, 'Broken light')
        self.assertContains(response, 'Request overview')
        self.assertContains(response, 'Submitted')
        self.assertContains(response, 'View requests')
        self.assertContains(response, 'View request')
        self.assertContains(response, 'cc-action-icon', count=1)
        self.assertContains(response, 'aria-label="View request')
        self.assertNotContains(response, 'aria-label="Delete request')

    def test_dashboard_counts_all_statuses_and_renders_eight_rows_in_two_queries(self):
        request = RequestFactory().get(reverse('web-dashboard'))
        request.user = self.admin
        with self.assertNumQueries(2):
            response = dashboard(request)
        self.assertContains(response, 'WEB - Room 101', count=1)

        MaintenanceRequest.objects.bulk_create([
            MaintenanceRequest(
                requester=self.requester, facility=self.item.facility, category=self.item.category,
                title=f'{label} fixture', description='Example request.', status=status,
            )
            for status, label in MaintenanceRequest.Status.choices
        ])
        with self.assertNumQueries(2):
            response = dashboard(request)
        self.assertContains(response, 'WEB - Room 101', count=8)
        self.assertContains(response, '<strong>9</strong>', html=True)
        self.assertContains(response, '<strong>2</strong>', html=True)

    def test_request_queue_filters_and_renders_results_in_two_queries(self):
        request = RequestFactory().get(reverse('web-request-list'), {
            'status': MaintenanceRequest.Status.UNDER_REVIEW, 'q': 'room 101',
        })
        request.user = self.admin
        with self.assertNumQueries(2):
            response = request_list(request)
        self.assertContains(response, 'Broken light')
        self.assertContains(response, 'WEB - Room 101')

    def test_root_redirects_to_campuscare_login(self):
        response = self.client.get(reverse('web-login-entry'))
        self.assertRedirects(response, reverse('web-login'))

    @override_settings(
        CAMPUSCARE_PUBLIC_DEMO_ACCOUNTS={'Administrator (web)': 'review.admin'},
        CAMPUSCARE_PUBLIC_DEMO_PASSWORD='Public-review-test-password',
        CAMPUSCARE_DEMO_APK_URL='https://downloads.example.com/campuscare.apk',
    )
    def test_review_details_appear_only_on_hosted_campuscare_login(self):
        self.assertNotContains(self.client.get(reverse('web-login')), 'review.admin')
        with override_settings(CAMPUSCARE_REVIEW_DEMO=True):
            login_page = self.client.get(reverse('web-login'))
            self.assertContains(login_page, 'review.admin')
            self.assertContains(login_page, 'Public-review-test-password')
            self.assertContains(login_page, 'href="https://downloads.example.com/campuscare.apk"')
            self.assertNotContains(self.client.get(reverse('admin:login')), 'review.admin')

    def test_campuscare_login_redirects_to_dashboard_even_with_admin_return_target(self):
        url = reverse('web-login')
        login_page = self.client.get(url)
        self.assertContains(login_page, 'Sign in · CampusCare')
        self.assertContains(
            login_page,
            '<img class="cc-login-logo" src="/static/maintenance/images/campuscare-emblem.webp" alt="CampusCare logo">',
            html=True,
        )
        self.assertNotContains(login_page, '<span>CampusCare</span>')
        response = self.client.post(url, {
            'username': self.admin.username, 'password': 'Test-password-123!',
            'next': reverse('admin:index'),
        })
        self.assertRedirects(response, reverse('web-dashboard'))
        self.assertRedirects(self.client.get(reverse('web-login-entry')), reverse('web-dashboard'))

    def test_campuscare_login_rejects_requesters_and_invalid_passwords(self):
        url = reverse('web-login')
        response = self.client.post(url, {'username': self.requester.username, 'password': 'Test-password-123!'})
        self.assertContains(response, 'Maintenance Administrator access required.')
        response = self.client.post(url, {'username': self.admin.username, 'password': 'invalid-password'})
        self.assertTrue(response.context['form'].errors)
        self.assertNotIn('_auth_user_id', self.client.session)

    def test_request_queue_paginates_in_tens(self):
        for index in range(11):
            MaintenanceRequest.objects.create(
                requester=self.requester,
                facility=self.item.facility,
                category=self.item.category,
                title=f'Additional request {index}',
                description='Additional maintenance request.',
            )
        self.client.force_login(self.admin)
        url = reverse('web-request-list')
        first_page = self.client.get(url)
        self.assertContains(first_page, 'Showing 1–10 of 12 requests')
        self.assertContains(first_page, 'Next')
        self.assertNotContains(first_page, 'Previous')
        second_page = self.client.get(url, {'page': 2})
        self.assertContains(second_page, 'Showing 11–12 of 12 requests')
        self.assertContains(second_page, 'Previous')
        self.assertNotContains(second_page, 'Next')

    def test_branded_login_keeps_django_return_target(self):
        dashboard = reverse('web-dashboard')
        response = self.client.get(reverse('admin:login'), {'next': dashboard})
        self.assertContains(response, 'Sign in · CampusCare')
        self.assertContains(response, f'name="next" value="{dashboard}"')

    def test_detail_notes_have_distinct_labels_and_keep_post_names(self):
        self.client.force_login(self.admin)
        response = self.client.get(reverse('web-request-detail', args=[self.item.pk]))
        for field_id in ('assignment-notes', 'status-notes'):
            self.assertContains(response, f'for="{field_id}"', count=1)
            self.assertContains(response, f'id="{field_id}"', count=1)
        for form in ('assignment_form', 'status_form'):
            self.assertEqual(response.context[form]['notes'].html_name, 'notes')

    def test_profile_photos_appear_in_request_queue_and_detail(self):
        photo = BytesIO()
        Image.new('RGB', (12, 12), 'navy').save(photo, format='JPEG')
        for user in (self.requester, self.technician):
            ProfilePhoto.objects.create(user=user, jpeg=photo.getvalue())
        Assignment.objects.create(
            request=self.item, technician=self.technician, assigned_by=self.admin,
        )
        requester_url = reverse('admin-profile-photo', args=[self.requester.pk])
        technician_url = reverse('admin-profile-photo', args=[self.technician.pk])

        self.client.force_login(self.admin)
        self.assertContains(self.client.get(reverse('web-request-list')), f'src="{requester_url}"')
        detail = self.client.get(reverse('web-request-detail', args=[self.item.pk]))
        for url in (requester_url, technician_url):
            self.assertContains(detail, f'src="{url}"')
            response = self.client.get(url)
            self.assertEqual(response.content, photo.getvalue())
            self.assertEqual(response['Content-Type'], 'image/jpeg')
            self.assertEqual(response['Cache-Control'], 'private, no-store')

        ProfilePhoto.objects.filter(user=self.technician).delete()
        detail = self.client.get(reverse('web-request-detail', args=[self.item.pk]))
        self.assertNotContains(detail, f'src="{technician_url}"')
        self.assertContains(detail, '<span class="cc-avatar" aria-hidden="true">W</span>', html=True)
        self.assertEqual(self.client.get(technician_url).status_code, 404)

    def test_django_admin_photo_requires_user_permissions(self):
        url = reverse('admin-profile-photo', args=[self.technician.pk])
        ProfilePhoto.objects.create(user=self.technician, jpeg=b'photo for permission test')
        self.assertEqual(self.client.get(url).status_code, 302)
        self.client.force_login(self.requester)
        self.assertEqual(self.client.get(url).status_code, 403)
        staff = User.objects.create_user(username='staff.viewer', is_staff=True)
        self.client.force_login(staff)
        self.assertEqual(self.client.get(url).status_code, 403)

        staff.user_permissions.add(Permission.objects.get(
            content_type__app_label='accounts', codename='view_user',
        ))
        for page in (
            reverse('admin:accounts_user_changelist'),
            reverse('admin:accounts_user_change', args=[self.technician.pk]),
        ):
            self.assertContains(self.client.get(page), f'src="{url}"')
        self.assertEqual(self.client.get(url).status_code, 200)

    def test_view_and_assignment_preserve_queue_search_filter_and_page(self):
        self.item.title = 'Light & switch issue'
        self.item.save(update_fields=['title'])
        MaintenanceRequest.objects.bulk_create([
            MaintenanceRequest(
                requester=self.requester, facility=self.item.facility, category=self.item.category,
                title=f'Light & switch problem {number}', description='Example request.', status='under_review',
            )
            for number in range(10)
        ])
        self.client.force_login(self.admin)
        state = {'q': 'Light & switch', 'status': 'under_review', 'page': 2}
        queue_url = reverse('web-request-list', query=state)
        detail_url = reverse('web-request-detail', args=[self.item.pk], query=state)
        assign_url = reverse('web-request-assign', args=[self.item.pk], query=state)
        status_url = reverse('web-request-status', args=[self.item.pk], query=state)
        queue = self.client.get(queue_url)
        self.assertContains(queue, f'href="{escape(detail_url)}"')
        detail = self.client.get(detail_url)
        self.assertContains(detail, f'href="{escape(queue_url)}"')
        self.assertContains(detail, f'action="{escape(assign_url)}"')
        self.assertContains(detail, f'action="{escape(status_url)}"')
        self.assertRedirects(self.client.post(assign_url, {'technician': self.technician.pk}), detail_url)
        self.assertRedirects(self.client.post(status_url, {'status': 'in_progress'}), detail_url)

    def test_invalid_request_updates_keep_notes_and_explain_errors(self):
        self.client.force_login(self.admin)
        for route, invalid_field, value, notes_id in (
            ('web-request-assign', 'technician', self.requester.pk, 'assignment-notes'),
            ('web-request-status', 'status', 'resolved', 'status-notes'),
        ):
            with self.subTest(route=route):
                url = reverse(route, args=[self.item.pk], query={'q': 'light', 'status': 'under_review'})
                response = self.client.post(url, {invalid_field: value, 'notes': 'Keep these notes.'})
                self.assertContains(response, 'Keep these notes.', status_code=400)
                self.assertContains(response, f'id="{notes_id}"', status_code=400)
                self.assertContains(response, 'aria-invalid="true"', status_code=400)
                self.assertContains(response, 'data-form-errors', status_code=400)
                self.assertContains(response, '?q=light&amp;status=under_review', status_code=400)
        self.assertFalse(self.item.status_history.exists())

    def test_request_history_displays_newest_update_first(self):
        for status, notes in [('submitted', 'Initial report'), ('under_review', 'Reviewed by operations')]:
            StatusHistory.objects.create(request=self.item, new_status=status, changed_by=self.admin, notes=notes)
        self.client.force_login(self.admin)
        response = self.client.get(reverse('web-request-detail', args=[self.item.pk]))
        self.assertContains(response, 'Reviewed by operations')
        self.assertContains(response, 'Initial report')
        self.assertLess(response.content.index(b'Reviewed by operations'), response.content.index(b'Initial report'))

    def test_assign_and_status_update(self):
        self.client.force_login(self.admin)
        detail = reverse('web-request-detail', args=[self.item.pk])
        self.assertEqual(self.client.get(detail).status_code, 200)
        response = self.client.post(reverse('web-request-assign', args=[self.item.pk]), {
            'technician': self.technician.pk,
        })
        self.assertRedirects(response, detail)
        self.item.refresh_from_db()
        self.assertEqual(self.item.status, MaintenanceRequest.Status.ASSIGNED)
        self.assertTrue(Assignment.objects.filter(request=self.item, technician=self.technician, is_active=True).exists())
        response = self.client.post(reverse('web-request-status', args=[self.item.pk]), {
            'status': MaintenanceRequest.Status.IN_PROGRESS,
            'notes': 'Technician started work.',
        })
        self.assertRedirects(response, detail)
        self.item.refresh_from_db()
        self.assertEqual(self.item.status, MaintenanceRequest.Status.IN_PROGRESS)
        self.assertTrue(StatusHistory.objects.filter(request=self.item, new_status=self.item.status).exists())

    def test_requester_cannot_assign_through_web(self):
        self.client.force_login(self.requester)
        response = self.client.post(reverse('web-request-assign', args=[self.item.pk]), {
            'technician': self.technician.pk,
        })
        self.assertEqual(response.status_code, 403)
        self.assertFalse(Assignment.objects.filter(request=self.item).exists())

    def test_request_tables_only_offer_view(self):
        self.client.force_login(self.admin)
        detail_url = reverse('web-request-detail', args=[self.item.pk])
        for page in ('web-dashboard', 'web-request-list'):
            with self.subTest(page=page):
                response = self.client.get(reverse(page))
                self.assertContains(response, f'href="{detail_url}"')
                self.assertContains(response, f'aria-label="View request {self.item.reference_number}"')
                self.assertNotContains(response, 'Delete request')
                self.assertNotContains(response, 'id="delete-modal"')

    def test_permanent_request_deletion_is_unavailable_on_the_web(self):
        superuser = User.objects.create_superuser(username='site.admin')
        self.client.force_login(superuser)
        delete_url = reverse('web-request-detail', args=[self.item.pk]) + 'delete/'
        self.assertEqual(self.client.post(delete_url).status_code, 404)
        admin_delete_url = reverse('admin:maintenance_maintenancerequest_delete', args=[self.item.pk])
        self.assertEqual(self.client.post(admin_delete_url, {'post': 'yes'}).status_code, 403)
        admin_list_url = reverse('admin:maintenance_maintenancerequest_changelist')
        self.assertNotContains(self.client.get(admin_list_url), 'value="delete_selected"')
        self.assertTrue(MaintenanceRequest.objects.filter(pk=self.item.pk).exists())

    def test_cancellation_preserves_request_records(self):
        assign_url = reverse('web-request-assign', args=[self.item.pk])
        detail_url = reverse('web-request-detail', args=[self.item.pk])
        status_url = reverse('web-request-status', args=[self.item.pk])
        self.client.force_login(self.admin)
        detail = self.client.get(detail_url)
        self.assertContains(detail, 'data-modal-open="cancel-request-modal"')
        self.assertContains(detail, 'id="cancel-request-modal" role="dialog"')
        self.assertContains(detail, '<input type="hidden" name="status" value="cancelled">', html=True)
        self.assertNotContains(detail, '<option value="cancelled">Cancelled</option>', html=True)
        self.client.post(assign_url, {'technician': self.technician.pk})
        assignment = Assignment.objects.get(request=self.item)
        history = StatusHistory.objects.get(request=self.item)
        attachment = Attachment.objects.create(
            request=self.item, uploaded_by=self.requester, file='evidence.pdf',
        )
        notification = Notification.objects.create(
            recipient=self.requester, maintenance_request=self.item,
            notification_type=Notification.Type.ASSIGNMENT, title='Assigned', message='Technician assigned.',
        )
        response = self.client.post(status_url, {'status': 'cancelled', 'notes': 'Duplicate request.'}, follow=True)
        self.assertRedirects(response, detail_url)
        self.assertContains(response, f'Request {self.item.reference_number} cancelled.')
        self.assertNotContains(response, 'data-modal-open="cancel-request-modal"')
        self.item.refresh_from_db()
        self.assertEqual(self.item.status, MaintenanceRequest.Status.CANCELLED)
        for record in (assignment, history, attachment, notification):
            record.refresh_from_db()
        cancellation = StatusHistory.objects.get(request=self.item, new_status='cancelled')
        self.assertEqual(cancellation.previous_status, MaintenanceRequest.Status.ASSIGNED)
        self.assertEqual(cancellation.changed_by, self.admin)
        self.assertEqual(cancellation.notes, 'Duplicate request.')
        response = self.client.post(status_url, {'status': 'cancelled', 'notes': 'Already resolved.'})
        self.assertContains(response, 'Select an available status and try again.', status_code=400)
        self.assertContains(response, 'Already resolved.', status_code=400)
        self.assertContains(response, 'data-modal-reopen', status_code=400)
        self.assertEqual(StatusHistory.objects.filter(request=self.item, new_status='cancelled').count(), 1)

    def test_cancellation_requires_administrator_csrf_and_post(self):
        detail_url = reverse('web-request-detail', args=[self.item.pk])
        status_url = reverse('web-request-status', args=[self.item.pk])
        data = {'status': 'cancelled'}
        self.assertEqual(self.client.post(status_url, data).status_code, 302)
        for user in (self.requester, self.technician):
            self.client.force_login(user)
            self.assertEqual(self.client.post(status_url, data).status_code, 403)
        client = Client(enforce_csrf_checks=True)
        client.force_login(self.admin)
        self.assertEqual(client.get(status_url, data).status_code, 405)
        self.assertEqual(client.post(status_url, data).status_code, 403)
        self.item.refresh_from_db()
        self.assertEqual(self.item.status, MaintenanceRequest.Status.UNDER_REVIEW)
        client.get(detail_url)
        token = client.cookies[settings.CSRF_COOKIE_NAME].value
        response = client.post(status_url, {**data, 'csrfmiddlewaretoken': token})
        self.assertRedirects(response, detail_url)
        self.item.refresh_from_db()
        self.assertEqual(self.item.status, MaintenanceRequest.Status.CANCELLED)

    def test_attachment_link_and_download_require_administrator_session(self):
        contents = b'%PDF-1.4\nExample evidence'
        with TemporaryDirectory() as directory, override_settings(MEDIA_ROOT=directory):
            attachment = Attachment.objects.create(
                request=self.item, uploaded_by=self.requester, caption='Inspection evidence',
                file=SimpleUploadedFile('evidence.pdf', contents), attachment_type=Attachment.Type.DOCUMENT,
            )
            url = reverse('web-request-attachment-download', args=[self.item.pk, attachment.pk])
            self.assertRedirects(
                self.client.get(url), f"{reverse('web-login')}?next={url}", fetch_redirect_response=False,
            )
            for user in (self.requester, self.technician):
                self.client.force_login(user)
                self.assertEqual(self.client.get(url).status_code, 403)
            self.client.force_login(self.admin)
            detail = self.client.get(reverse('web-request-detail', args=[self.item.pk]))
            self.assertContains(detail, f'href="{url}"')
            self.assertNotContains(detail, attachment.file.url)
            response = self.client.get(url)
            self.assertEqual(response.status_code, 200)
            self.assertEqual(b''.join(response.streaming_content), contents)
            filename = PurePosixPath(attachment.file.name).name
            self.assertEqual(response['Content-Disposition'], f'attachment; filename="{filename}"')
            self.assertIn('no-store', response['Cache-Control'])
            self.assertEqual(self.client.post(url).status_code, 405)
            other_request = MaintenanceRequest.objects.create(
                requester=self.requester, facility=self.item.facility, category=self.item.category,
                title='Other request', description='Another request.',
            )
            wrong_request_url = reverse('web-request-attachment-download', args=[other_request.pk, attachment.pk])
            self.assertEqual(self.client.get(wrong_request_url).status_code, 404)
            attachment.file.storage.delete(attachment.file.name)
            self.assertEqual(self.client.get(url).status_code, 404)

    def test_logout_requires_post_and_returns_to_login(self):
        self.client.force_login(self.admin)
        self.assertEqual(self.client.get(reverse('web-logout')).status_code, 405)
        response = self.client.post(reverse('web-logout'))
        self.assertRedirects(response, reverse('web-login'))
        self.assertNotIn('_auth_user_id', self.client.session)

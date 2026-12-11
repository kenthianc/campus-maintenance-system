from pathlib import Path
from tempfile import TemporaryDirectory
from uuid import uuid4

from django.core.files.uploadedfile import SimpleUploadedFile
from django.test import Client, override_settings
from django.urls import reverse
from rest_framework.test import APITestCase

from accounts.models import User
from facilities.models import Building, Facility, ServiceCategory
from maintenance.models import Assignment, Attachment, MaintenanceRequest, StatusHistory
from notifications.models import Notification


class CampusCareApiTests(APITestCase):
    @classmethod
    def setUpTestData(cls):
        cls.requester = User.objects.create_user('requester', password='Test-password-123!', role=User.Role.REQUESTER)
        cls.other_requester = User.objects.create_user('other', password='Test-password-123!', role=User.Role.REQUESTER)
        cls.admin = User.objects.create_user('admin', password='Test-password-123!', role=User.Role.MAINTENANCE_ADMINISTRATOR)
        cls.technician = User.objects.create_user('technician', password='Test-password-123!', role=User.Role.TECHNICIAN)
        building = Building.objects.create(code='API', name='API Building')
        cls.facility = Facility.objects.create(building=building, code='101', name='Room 101')
        cls.category = ServiceCategory.objects.create(name='Electrical')

    def authenticate(self, user):
        self.client.force_authenticate(user=user)

    def test_token_login_and_current_user(self):
        response = self.client.post(reverse('token_obtain_pair'), {
            'username': 'requester', 'password': 'Test-password-123!'
        })
        self.assertEqual(response.status_code, 200)
        self.assertIn('access', response.data)
        self.client.credentials(HTTP_AUTHORIZATION=f"Bearer {response.data['access']}")
        profile = self.client.get(reverse('current_user'))
        self.assertEqual(profile.data['role'], User.Role.REQUESTER)

    def test_anonymous_request_is_rejected(self):
        self.assertEqual(self.client.get(reverse('request-list')).status_code, 401)

    def test_summary_pages_keep_role_scope_and_leave_detail_and_legacy_list_intact(self):
        visible = MaintenanceRequest.objects.create(
            requester=self.requester, facility=self.facility, category=self.category,
            title='Faulty outlet', description='The outlet has no power.',
        )
        StatusHistory.objects.create(request=visible, new_status=visible.status, changed_by=self.requester)
        MaintenanceRequest.objects.create(
            requester=self.other_requester, facility=self.facility, category=self.category,
            title='Broken lamp', description='The lamp does not work.',
        )
        self.authenticate(self.requester)
        path = reverse('request-list')
        summary = self.client.get(path, {'summary': '1', 'status': 'submitted'})
        self.assertEqual(summary.status_code, 200)
        self.assertEqual(summary.data['count'], 1)
        self.assertEqual(set(summary.data['results'][0]), {'id', 'reference_number', 'title', 'status', 'priority'})
        self.assertEqual(summary.data['results'][0]['id'], visible.pk)
        full_list = self.client.get(path)
        self.assertEqual(len(full_list.data['results'][0]['status_history']), 1)
        detail = self.client.get(reverse('request-detail', args=[visible.pk]), {'summary': '1'})
        self.assertEqual(detail.data['description'], visible.description)
        self.assertEqual(len(detail.data['status_history']), 1)

    def test_requester_creates_request_with_history_and_cannot_see_other_users(self):
        self.authenticate(self.requester)
        created = self.client.post(reverse('request-list'), {
            'facility': self.facility.pk, 'category': self.category.pk,
            'title': 'Faulty outlet', 'description': 'The outlet has no power.',
            'priority': MaintenanceRequest.Priority.URGENT,
        })
        self.assertEqual(created.status_code, 201)
        request = MaintenanceRequest.objects.get(pk=created.data['id'])
        self.assertEqual(request.requester, self.requester)
        self.assertEqual(request.priority, MaintenanceRequest.Priority.MEDIUM)
        self.assertEqual(StatusHistory.objects.filter(request=request).count(), 1)
        self.authenticate(self.other_requester)
        self.assertEqual(self.client.get(reverse('request-detail', args=[request.pk])).status_code, 404)

    def test_submission_retries_return_the_original_request_without_an_extra_history_record(self):
        url = reverse('request-list')
        key = str(uuid4())
        item = {
            'facility': self.facility.pk, 'category': self.category.pk,
            'title': 'Faulty outlet', 'description': 'The outlet has no power.',
        }
        self.authenticate(self.requester)
        self.assertEqual(self.client.post(url, item, HTTP_IDEMPOTENCY_KEY='invalid').status_code, 400)
        created = self.client.post(url, item, HTTP_IDEMPOTENCY_KEY=key)
        returned = self.client.post(url, item, HTTP_IDEMPOTENCY_KEY=key)
        self.assertEqual(created.status_code, 201)
        self.assertEqual(returned.status_code, 200)
        self.assertEqual(returned.data['reference_number'], created.data['reference_number'])
        self.assertEqual(MaintenanceRequest.objects.filter(requester=self.requester).count(), 1)
        self.assertEqual(StatusHistory.objects.filter(request_id=created.data['id']).count(), 1)
        self.authenticate(self.other_requester)
        other = self.client.post(url, item, HTTP_IDEMPOTENCY_KEY=key)
        self.assertEqual(other.status_code, 201)
        self.assertNotEqual(other.data['id'], created.data['id'])
        self.authenticate(self.technician)
        self.assertEqual(self.client.post(url, item, HTTP_IDEMPOTENCY_KEY=key).status_code, 403)

    def test_photo_upload_retry_uses_the_same_record_and_stored_file(self):
        item = MaintenanceRequest.objects.create(
            requester=self.requester, facility=self.facility, category=self.category,
            title='Broken fixture', description='The fixture is broken.',
        )
        url = reverse('request-attachments', args=[item.pk])
        key = str(uuid4())
        with TemporaryDirectory() as directory, override_settings(MEDIA_ROOT=directory):
            self.authenticate(self.requester)
            for expected_status in (201, 200):
                photo = SimpleUploadedFile('evidence.jpg', b'\xff\xd8\xff\xe0example', content_type='image/jpeg')
                response = self.client.post(
                    url, {'file': photo, 'caption': 'Damaged fixture'}, format='multipart', HTTP_IDEMPOTENCY_KEY=key,
                )
                self.assertEqual(response.status_code, expected_status)
                self.assertEqual(response.data['id'], Attachment.objects.get(request=item).pk)
                self.assertEqual(response.data['attachment_type'], Attachment.Type.PHOTO)
            self.assertEqual(len(list(Path(directory).rglob('*.jpg'))), 1)
            admin_web = Client()
            admin_web.force_login(self.admin)
            detail = admin_web.get(reverse('web-request-detail', args=[item.pk]))
            attachment_url = reverse('web-request-attachment-download', args=[item.pk, response.data['id']])
            self.assertContains(detail, 'Damaged fixture')
            self.assertContains(detail, f'href="{attachment_url}"')
            self.authenticate(self.other_requester)
            self.assertEqual(self.client.post(url, {}, format='multipart', HTTP_IDEMPOTENCY_KEY=key).status_code, 404)

    def test_admin_assigns_technician_and_technician_resolves(self):
        request = MaintenanceRequest.objects.create(
            requester=self.requester, facility=self.facility, category=self.category,
            title='Broken light', description='Light is broken.',
            status=MaintenanceRequest.Status.UNDER_REVIEW,
        )
        self.authenticate(self.admin)
        assigned = self.client.post(reverse('assignment-assign'), {
            'request': request.pk, 'technician': self.technician.pk,
        })
        self.assertEqual(assigned.status_code, 201)
        self.assertEqual(Notification.objects.filter(
            recipient=self.technician, maintenance_request=request, notification_type=Notification.Type.ASSIGNMENT,
        ).count(), 1)
        request.refresh_from_db()
        self.assertEqual(request.status, MaintenanceRequest.Status.ASSIGNED)
        self.assertTrue(Assignment.objects.filter(request=request, technician=self.technician, is_active=True).exists())
        self.authenticate(self.technician)
        response = self.client.post(reverse('request-transition', args=[request.pk]), {'status': 'in_progress'})
        self.assertEqual(response.status_code, 200)
        with TemporaryDirectory() as directory, override_settings(MEDIA_ROOT=directory):
            evidence = SimpleUploadedFile('repair.jpg', b'\xff\xd8\xff\xe0example', content_type='image/jpeg')
            upload = self.client.post(reverse('request-attachments', args=[request.pk]), {
                'file': evidence, 'caption': 'After repair',
            }, format='multipart')
            self.assertEqual(upload.status_code, 201)
            response = self.client.post(reverse('request-transition', args=[request.pk]), {
                'status': 'resolved', 'notes': 'Replaced the faulty fixture.',
            })
            self.assertEqual(response.status_code, 200)
            self.assertEqual(response.data['building_name'], 'API Building')
            self.assertEqual(response.data['facility_name'], 'Room 101')
            self.assertEqual(response.data['attachments'][0]['id'], upload.data['id'])
            self.assertEqual(response.data['status_history'][-1]['notes'], 'Replaced the faulty fixture.')
            self.assertTrue(Notification.objects.filter(
                recipient=self.requester, maintenance_request=request, title='Request resolved',
            ).exists())
            self.assertFalse(Notification.objects.filter(
                recipient=self.technician, maintenance_request=request, title='Request resolved',
            ).exists())
            self.authenticate(self.other_requester)
            self.assertEqual(self.client.get(reverse('request-detail', args=[request.pk])).status_code, 404)
        self.assertIsNotNone(MaintenanceRequest.objects.get(pk=request.pk).resolved_at)

    def test_requester_cannot_assign_or_change_another_request(self):
        request = MaintenanceRequest.objects.create(
            requester=self.other_requester, facility=self.facility, category=self.category,
            title='Leaking pipe', description='Pipe leaks.',
        )
        self.authenticate(self.requester)
        self.assertEqual(self.client.post(reverse('assignment-assign'), {
            'request': request.pk, 'technician': self.technician.pk,
        }).status_code, 403)
        self.assertEqual(self.client.post(reverse('request-transition', args=[request.pk]), {
            'status': 'cancelled',
        }).status_code, 404)

    def test_notifications_are_private_and_mark_read(self):
        notification = Notification.objects.create(
            recipient=self.requester, notification_type=Notification.Type.GENERAL,
            title='Maintenance update', message='A request was updated.',
        )
        self.authenticate(self.other_requester)
        self.assertEqual(self.client.get(reverse('notification-detail', args=[notification.pk])).status_code, 404)
        self.authenticate(self.requester)
        response = self.client.post(reverse('notification-mark-read', args=[notification.pk]))
        self.assertEqual(response.status_code, 200)
        notification.refresh_from_db()
        self.assertTrue(notification.is_read)

    def test_complete_role_workflow_and_invalid_transition(self):
        self.authenticate(self.requester)
        created = self.client.post(reverse('request-list'), {
            'facility': self.facility.pk, 'category': self.category.pk,
            'title': 'Classroom lights are flickering', 'description': 'The ceiling lights flicker during class.',
        })
        self.assertEqual(created.status_code, 201)
        request_id = created.data['id']
        self.authenticate(self.admin)
        review = self.client.post(reverse('request-transition', args=[request_id]), {'status': 'under_review'})
        self.assertEqual(review.status_code, 200)
        assigned = self.client.post(reverse('assignment-assign'), {
            'request': request_id, 'technician': self.technician.pk,
        })
        self.assertEqual(assigned.status_code, 201)
        self.authenticate(self.technician)
        self.assertEqual(self.client.post(reverse('request-transition', args=[request_id]), {
            'status': 'closed',
        }).status_code, 403)
        for new_status in ('in_progress', 'resolved'):
            self.assertEqual(self.client.post(reverse('request-transition', args=[request_id]), {
                'status': new_status,
            }).status_code, 200)
        self.authenticate(self.admin)
        self.assertEqual(self.client.post(reverse('request-transition', args=[request_id]), {
            'status': 'closed',
        }).status_code, 200)
        self.assertEqual(StatusHistory.objects.filter(request_id=request_id).count(), 6)

    def test_upload_validation_and_request_privacy(self):
        request = MaintenanceRequest.objects.create(
            requester=self.requester, facility=self.facility, category=self.category,
            title='Broken fixture', description='The fixture is broken.',
        )
        upload_url = reverse('request-attachments', args=[request.pk])
        with TemporaryDirectory() as directory, override_settings(MEDIA_ROOT=directory):
            self.authenticate(self.requester)
            invalid = SimpleUploadedFile('bad.png', b'not a PNG', content_type='image/png')
            self.assertEqual(self.client.post(upload_url, {'file': invalid}, format='multipart').status_code, 400)
            oversized = SimpleUploadedFile('large.pdf', b'%PDF-' + b'x' * (5 * 1024 * 1024), content_type='application/pdf')
            self.assertEqual(self.client.post(upload_url, {'file': oversized}, format='multipart').status_code, 400)
            valid = SimpleUploadedFile('evidence.pdf', b'%PDF-1.4\nexample', content_type='application/pdf')
            uploaded = self.client.post(upload_url, {'file': valid}, format='multipart')
            self.assertEqual(uploaded.status_code, 201)
            download_url = reverse('request-download-attachment', args=[request.pk, uploaded.data['id']])
            self.authenticate(self.other_requester)
            self.assertEqual(self.client.get(upload_url).status_code, 404)
            self.assertEqual(self.client.get(download_url).status_code, 404)
            self.authenticate(self.requester)
            download = self.client.get(download_url)
            self.assertEqual(download.status_code, 200)
            download.close()

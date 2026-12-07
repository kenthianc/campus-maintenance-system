from django.test import TestCase
from django.urls import reverse

from accounts.models import User
from facilities.models import Building, Facility, ServiceCategory
from maintenance.models import Assignment, MaintenanceRequest, StatusHistory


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
        self.assertContains(response, 'Show')
        self.assertContains(response, 'Delete')
        self.assertContains(response, 'cc-action-icon', count=2)
        self.assertContains(response, 'aria-label="Show request')
        self.assertContains(response, 'aria-label="Delete request')

    def test_root_redirects_to_login_with_dashboard_destination(self):
        response = self.client.get(reverse('web-login-entry'))
        self.assertRedirects(
            response, f"{reverse('admin:login')}?next={reverse('web-dashboard')}",
            fetch_redirect_response=False,
        )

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
            self.assertContains(response, f'id="{field_id}" name="notes"', count=1)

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

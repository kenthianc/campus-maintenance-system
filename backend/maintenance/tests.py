import os
from io import StringIO
from unittest.mock import patch

from django.core.exceptions import ValidationError
from django.core.management import call_command
from django.db import IntegrityError, transaction
from django.test import TestCase, override_settings

from accounts.models import User
from facilities.models import Building, Facility, ServiceCategory

from .models import Assignment, MaintenanceRequest, StatusHistory
from .services import transition_request


class DemoSeedTests(TestCase):
    @override_settings(
        CAMPUSCARE_REVIEW_DEMO=True,
        CAMPUSCARE_PUBLIC_DEMO_ACCOUNTS={"Administrator (web)": "maria.santos"},
        CAMPUSCARE_PUBLIC_DEMO_PASSWORD="Public-review-test-password",
        PASSWORD_HASHERS=["django.contrib.auth.hashers.MD5PasswordHasher"],
    )
    def test_review_accounts_can_use_campuscare_without_django_admin_access(self):
        password = "Hosted-demo-test-password"
        with patch.dict(os.environ, {"CAMPUSCARE_DEMO_PASSWORD": password}):
            call_command("seed_demo_data", stdout=StringIO())

        self.assertFalse(User.objects.filter(is_superuser=True).exists())
        self.assertFalse(User.objects.filter(is_staff=True).exists())
        reviewer = User.objects.get(username="admin.campuscare")
        self.assertEqual(reviewer.role, User.Role.MAINTENANCE_ADMINISTRATOR)
        self.assertTrue(reviewer.check_password(password))
        self.assertFalse(reviewer.check_password("Public-review-test-password"))
        reviewer = User.objects.get(username="maria.santos")
        response = self.client.post("/login/", {
            "username": reviewer.username, "password": "Public-review-test-password",
        })
        self.assertRedirects(response, "/dashboard/")
        self.assertRedirects(self.client.get("/admin/"), "/admin/login/?next=/admin/")


class MaintenanceTestCase(TestCase):
    @classmethod
    def setUpTestData(cls):
        cls.requester = User.objects.create_user(
            username="requester.test",
            password="A-secure-test-password-123!",
            role=User.Role.REQUESTER,
        )
        cls.administrator = User.objects.create_user(
            username="administrator.test",
            password="A-secure-test-password-123!",
            role=User.Role.MAINTENANCE_ADMINISTRATOR,
        )
        cls.technician = User.objects.create_user(
            username="technician.test",
            password="A-secure-test-password-123!",
            role=User.Role.TECHNICIAN,
        )
        cls.other_technician = User.objects.create_user(
            username="technician.other",
            password="A-secure-test-password-123!",
            role=User.Role.TECHNICIAN,
        )
        building = Building.objects.create(code="TEST", name="Test Building")
        cls.facility = Facility.objects.create(
            building=building,
            code="101",
            name="Test Room",
        )
        cls.category = ServiceCategory.objects.create(name="Test Category")

    def create_request(self, status=MaintenanceRequest.Status.SUBMITTED):
        return MaintenanceRequest.objects.create(
            requester=self.requester,
            facility=self.facility,
            category=self.category,
            title="Test maintenance request",
            description="A test request used to verify the maintenance workflow.",
            status=status,
        )


class RequestTransitionTests(MaintenanceTestCase):
    def test_valid_transition_updates_request_and_creates_history(self):
        request = self.create_request()

        updated = transition_request(
            request,
            MaintenanceRequest.Status.UNDER_REVIEW,
            self.administrator,
            "Request details verified.",
        )

        self.assertEqual(updated.status, MaintenanceRequest.Status.UNDER_REVIEW)
        history = StatusHistory.objects.get(request=updated)
        self.assertEqual(history.previous_status, MaintenanceRequest.Status.SUBMITTED)
        self.assertEqual(history.new_status, MaintenanceRequest.Status.UNDER_REVIEW)
        self.assertEqual(history.changed_by, self.administrator)

    def test_invalid_transition_does_not_change_request(self):
        request = self.create_request()

        with self.assertRaises(ValidationError):
            transition_request(
                request,
                MaintenanceRequest.Status.RESOLVED,
                self.administrator,
            )

        request.refresh_from_db()
        self.assertEqual(request.status, MaintenanceRequest.Status.SUBMITTED)
        self.assertFalse(StatusHistory.objects.filter(request=request).exists())

    def test_resolved_transition_sets_resolved_timestamp(self):
        request = self.create_request(MaintenanceRequest.Status.IN_PROGRESS)

        updated = transition_request(
            request,
            MaintenanceRequest.Status.RESOLVED,
            self.technician,
            "Repair completed and verified.",
        )

        self.assertIsNotNone(updated.resolved_at)

    def test_reopening_resolved_request_clears_resolved_timestamp(self):
        request = self.create_request(MaintenanceRequest.Status.IN_PROGRESS)
        request = transition_request(
            request,
            MaintenanceRequest.Status.RESOLVED,
            self.technician,
        )

        reopened = transition_request(
            request,
            MaintenanceRequest.Status.IN_PROGRESS,
            self.administrator,
            "Issue recurred during verification.",
        )

        self.assertIsNone(reopened.resolved_at)


class AssignmentTests(MaintenanceTestCase):
    def test_assignment_requires_technician_role(self):
        assignment = Assignment(
            request=self.create_request(),
            technician=self.requester,
            assigned_by=self.administrator,
        )

        with self.assertRaises(ValidationError):
            assignment.full_clean()

    def test_only_one_active_assignment_is_allowed(self):
        request = self.create_request()
        Assignment.objects.create(
            request=request,
            technician=self.technician,
            assigned_by=self.administrator,
        )

        with self.assertRaises(IntegrityError), transaction.atomic():
            Assignment.objects.create(
                request=request,
                technician=self.other_technician,
                assigned_by=self.administrator,
            )

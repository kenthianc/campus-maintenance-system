from django.test import TestCase

from .models import User


class CampusCareUserManagerTests(TestCase):
    def test_superuser_uses_maintenance_administrator_role(self):
        user = User.objects.create_superuser(
            username="system.admin",
            email="admin@example.test",
            password="A-secure-test-password-123!",
        )

        self.assertEqual(user.role, User.Role.MAINTENANCE_ADMINISTRATOR)
        self.assertTrue(user.is_staff)
        self.assertTrue(user.is_superuser)

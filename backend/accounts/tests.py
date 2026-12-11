from django.test import TestCase
from django.urls import reverse
from rest_framework.test import APITestCase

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


class RequesterRegistrationTests(APITestCase):
    def test_public_registration_only_grants_requester_access(self):
        password = 'A-secure-test-password-123!'
        response = self.client.post(reverse('requester-register'), {
            'username': 'new.requester', 'password': password,
            'role': User.Role.MAINTENANCE_ADMINISTRATOR, 'is_staff': True, 'is_superuser': True,
        })
        self.assertEqual(response.status_code, 201)
        self.assertNotIn('password', response.data)
        user = User.objects.get(username='new.requester')
        self.assertEqual(user.role, User.Role.REQUESTER)
        self.assertFalse(user.is_staff or user.is_superuser)
        self.assertTrue(user.check_password(password))
        token = self.client.post(reverse('token_obtain_pair'), {'username': user.username, 'password': password})
        self.assertEqual(token.status_code, 200)
        self.client.credentials(HTTP_AUTHORIZATION=f"Bearer {token.data['access']}")
        self.assertEqual(self.client.get(reverse('current_user')).data['role'], User.Role.REQUESTER)

    def test_registration_rejects_duplicate_username_and_weak_password(self):
        User.objects.create_user(username='taken')
        url = reverse('requester-register')
        duplicate = self.client.post(url, {'username': 'taken', 'password': 'A-secure-test-password-123!'})
        self.assertEqual(duplicate.status_code, 400)
        self.assertIn('username', duplicate.data)
        weak = self.client.post(url, {'username': 'fresh', 'password': 'password'})
        self.assertEqual(weak.status_code, 400)
        self.assertIn('password', weak.data)
        self.assertFalse(User.objects.filter(username='fresh').exists())

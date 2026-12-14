from io import BytesIO

from PIL import Image
from django.core.files.uploadedfile import SimpleUploadedFile
from django.test import TestCase
from django.urls import reverse
from rest_framework.test import APITestCase

from .models import ProfilePhoto, User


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


class ProfilePhotoTests(APITestCase):
    def setUp(self):
        self.requester = User.objects.create_user(username='requester')
        self.technician = User.objects.create_user(username='tech', role=User.Role.TECHNICIAN)
        self.url = reverse('current-user-photo')

    def photo(self, color):
        output = BytesIO()
        Image.new('RGB', (620, 310), color).save(output, format='PNG')
        return SimpleUploadedFile('photo.png', output.getvalue(), content_type='image/png')

    def test_each_mobile_role_can_only_read_and_replace_its_own_photo(self):
        self.client.force_authenticate(self.requester)
        self.assertFalse(self.client.get(reverse('current_user')).data['has_profile_photo'])
        self.assertEqual(self.client.get(self.url).status_code, 404)
        uploaded = self.client.put(self.url, {
            'photo': self.photo('red'), 'user': self.technician.pk,
        }, format='multipart')
        self.assertEqual(uploaded.status_code, 200)
        self.assertEqual(uploaded['Content-Type'], 'image/jpeg')
        self.assertEqual(uploaded['Cache-Control'], 'private, no-store')
        with Image.open(BytesIO(uploaded.content)) as image:
            self.assertEqual(image.size, (512, 256))
        self.assertTrue(self.client.get(reverse('current_user')).data['has_profile_photo'])
        self.assertEqual(self.client.get(self.url).content, uploaded.content)

        self.client.force_authenticate(self.technician)
        self.assertEqual(self.client.get(self.url).status_code, 404)
        self.assertEqual(self.client.put(self.url, {
            'photo': self.photo('green'),
        }, format='multipart').status_code, 200)
        replacement = self.client.put(self.url, {'photo': self.photo('blue')}, format='multipart')
        self.assertEqual(replacement.status_code, 200)
        self.assertEqual(self.client.get(self.url).content, replacement.content)
        self.assertEqual(ProfilePhoto.objects.count(), 2)

        self.client.force_authenticate(self.requester)
        self.assertEqual(self.client.get(self.url).content, uploaded.content)

    def test_invalid_uploads_preserve_the_current_photo(self):
        self.client.force_authenticate(self.requester)
        original = self.client.put(self.url, {'photo': self.photo('red')}, format='multipart')
        for upload in (
            SimpleUploadedFile('fake.png', b'not an image', content_type='image/png'),
            SimpleUploadedFile('large.png', b'x' * (5 * 1024 * 1024 + 1), content_type='image/png'),
        ):
            with self.subTest(filename=upload.name):
                rejected = self.client.put(self.url, {'photo': upload}, format='multipart')
                self.assertEqual(rejected.status_code, 400)
        self.assertEqual(self.client.get(self.url).content, original.content)

    def test_requires_authentication_and_a_mobile_role(self):
        self.assertEqual(self.client.get(self.url).status_code, 401)
        self.assertEqual(self.client.put(self.url, {}, format='multipart').status_code, 401)
        admin = User.objects.create_user(username='admin', role=User.Role.MAINTENANCE_ADMINISTRATOR)
        self.client.force_authenticate(admin)
        self.assertEqual(self.client.get(self.url).status_code, 403)
        self.assertEqual(self.client.put(self.url, {}, format='multipart').status_code, 403)

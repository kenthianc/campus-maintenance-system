from django.conf import settings
from django.contrib.auth.models import AbstractUser, UserManager
from django.db import models


class CampusCareUserManager(UserManager):
    def create_superuser(self, username, email=None, password=None, **extra_fields):
        extra_fields.setdefault("role", User.Role.MAINTENANCE_ADMINISTRATOR)
        return super().create_superuser(username, email, password, **extra_fields)


class User(AbstractUser):
    class Role(models.TextChoices):
        REQUESTER = "requester", "Requester"
        MAINTENANCE_ADMINISTRATOR = "maintenance_administrator", "Maintenance Administrator"
        TECHNICIAN = "technician", "Technician"

    role = models.CharField(max_length=30, choices=Role.choices, default=Role.REQUESTER)
    institutional_id = models.CharField(max_length=50, unique=True, null=True, blank=True)
    department = models.CharField(max_length=150, blank=True)
    phone_number = models.CharField(max_length=30, blank=True)

    objects = CampusCareUserManager()

    class Meta:
        ordering = ("last_name", "first_name", "username")

    def __str__(self):
        return self.get_full_name() or self.username


class ProfilePhoto(models.Model):
    user = models.OneToOneField(
        settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name='profile_photo',
    )
    jpeg = models.BinaryField(editable=False)

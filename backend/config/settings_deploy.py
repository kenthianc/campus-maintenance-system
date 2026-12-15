"""Settings for HTTPS staging and production environments."""

import os
from pathlib import Path

from django.core.exceptions import ImproperlyConfigured

from . import settings as base_settings
from .settings import *  # noqa: F403


DEBUG = False
configured_hosts = os.getenv('DJANGO_ALLOWED_HOSTS', os.getenv('RENDER_EXTERNAL_HOSTNAME', ''))
ALLOWED_HOSTS = [host.strip() for host in configured_hosts.split(',') if host.strip()]
if not ALLOWED_HOSTS or '*' in ALLOWED_HOSTS:
    raise ImproperlyConfigured('Set DJANGO_ALLOWED_HOSTS to the deployed hostnames.')
if not base_settings.SECRET_KEY:
    raise ImproperlyConfigured('Set DJANGO_SECRET_KEY for this deployment.')

SECURE_SSL_REDIRECT = True
SECURE_HSTS_SECONDS = 3600
SESSION_COOKIE_SECURE = True
CSRF_COOKIE_SECURE = True

if os.getenv('DJANGO_TRUST_PROXY_HTTPS') == '1':
    SECURE_PROXY_SSL_HEADER = ('HTTP_X_FORWARDED_PROTO', 'https')

STATIC_URL = '/static/'
STATIC_ROOT = Path(os.getenv('DJANGO_STATIC_ROOT') or base_settings.BASE_DIR / 'staticfiles')
MEDIA_ROOT = Path(os.getenv('DJANGO_MEDIA_ROOT') or base_settings.BASE_DIR / 'media')
STORAGES = {
    'default': {'BACKEND': 'django.core.files.storage.FileSystemStorage'},
    'staticfiles': {'BACKEND': 'django.contrib.staticfiles.storage.ManifestStaticFilesStorage'},
}

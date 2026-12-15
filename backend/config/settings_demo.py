"""Settings for the hosted student demo."""

import os

from botocore.config import Config
from django.core.exceptions import ImproperlyConfigured

from . import settings_deploy as deployment
from .settings_deploy import *  # noqa: F403


CAMPUSCARE_REVIEW_DEMO = True
CAMPUSCARE_PUBLIC_DEMO_ACCOUNTS = {
    'Administrator (web)': 'maria.santos',
    'Requester (Android)': 'bea.martinez',
    'Technician (Android)': 'tech.jose.cruz',
}
CAMPUSCARE_PUBLIC_DEMO_PASSWORD = os.getenv('CAMPUSCARE_PUBLIC_DEMO_PASSWORD', '')
CAMPUSCARE_DEMO_APK_URL = os.getenv('CAMPUSCARE_DEMO_APK_URL', '')

required_environment = (
    'SUPABASE_DB_HOST',
    'SUPABASE_DB_USER',
    'SUPABASE_DB_PASSWORD',
    'SUPABASE_STORAGE_URL',
    'SUPABASE_STORAGE_ACCESS_KEY',
    'SUPABASE_STORAGE_SECRET_KEY',
)
missing_environment = [key for key in required_environment if not os.getenv(key)]
if missing_environment:
    raise ImproperlyConfigured(f"Set the demo environment variables: {', '.join(missing_environment)}.")

DATABASES = {
    'default': {
        'ENGINE': 'django.db.backends.postgresql',
        'NAME': 'postgres',
        'HOST': os.environ['SUPABASE_DB_HOST'],
        'USER': os.environ['SUPABASE_DB_USER'],
        'PASSWORD': os.environ['SUPABASE_DB_PASSWORD'],
        'PORT': '5432',
        'OPTIONS': {'sslmode': 'require'},
    },
}

MIDDLEWARE = [
    deployment.MIDDLEWARE[0],
    'whitenoise.middleware.WhiteNoiseMiddleware',
    *deployment.MIDDLEWARE[1:],
]

STORAGES = {
    'default': {
        'BACKEND': 'storages.backends.s3.S3Storage',
        'OPTIONS': {
            'endpoint_url': os.environ['SUPABASE_STORAGE_URL'],
            'region_name': 'ap-southeast-1',
            'bucket_name': 'campuscare-evidence',
            'access_key': os.environ['SUPABASE_STORAGE_ACCESS_KEY'],
            'secret_key': os.environ['SUPABASE_STORAGE_SECRET_KEY'],
            'default_acl': None,
            'file_overwrite': False,
            'client_config': Config(
                signature_version='s3v4',
                s3={'addressing_style': 'path'},
                request_checksum_calculation='when_required',
                response_checksum_validation='when_required',
            ),
        },
    },
    'staticfiles': {'BACKEND': 'whitenoise.storage.CompressedManifestStaticFilesStorage'},
}

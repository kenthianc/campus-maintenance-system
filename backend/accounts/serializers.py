from io import BytesIO

from PIL import Image, ImageOps
from django.contrib.auth.password_validation import validate_password
from django.core.exceptions import ValidationError
from django.db import IntegrityError, transaction
from rest_framework import serializers

from .models import ProfilePhoto, User


class UserSerializer(serializers.ModelSerializer):
    has_profile_photo = serializers.SerializerMethodField()

    def get_has_profile_photo(self, user) -> bool:
        return ProfilePhoto.objects.filter(user=user).exists()

    class Meta:
        model = User
        fields = (
            'id', 'username', 'first_name', 'last_name', 'email', 'role',
            'department', 'has_profile_photo',
        )


class ProfilePhotoUploadSerializer(serializers.Serializer):
    photo = serializers.FileField()

    def validate_photo(self, file):
        if file.size > 5 * 1024 * 1024:
            raise serializers.ValidationError('Choose a photo that is 5 MB or smaller.')
        try:
            with Image.open(file, formats=('JPEG', 'PNG')) as image:
                if image.width * image.height > 16_000_000:
                    raise serializers.ValidationError('Choose a photo under 16 megapixels.')
                image = ImageOps.exif_transpose(image)
                image.thumbnail((512, 512))
                rgba = image.convert('RGBA')
                rgb = Image.new('RGB', rgba.size, 'white')
                rgb.paste(rgba, mask=rgba.getchannel('A'))
                output = BytesIO()
                rgb.save(output, format='JPEG', quality=85)
                return output.getvalue()
        except (OSError, ValueError, Image.DecompressionBombError) as error:
            raise serializers.ValidationError('Choose a valid JPEG or PNG photo.') from error


class RequesterRegistrationSerializer(serializers.ModelSerializer):
    password = serializers.CharField(write_only=True, trim_whitespace=False, max_length=128)

    class Meta:
        model = User
        fields = ('id', 'username', 'password', 'role')
        read_only_fields = ('id', 'role')

    def validate(self, attrs):
        try:
            validate_password(attrs['password'], user=User(username=attrs['username']))
        except ValidationError as error:
            raise serializers.ValidationError({'password': error.messages}) from error
        return attrs

    def create(self, validated_data):
        try:
            with transaction.atomic():
                return User.objects.create_user(**validated_data, role=User.Role.REQUESTER)
        except IntegrityError as error:
            if User.objects.filter(username=validated_data['username']).exists():
                raise serializers.ValidationError({'username': 'This username is already taken.'}) from error
            raise

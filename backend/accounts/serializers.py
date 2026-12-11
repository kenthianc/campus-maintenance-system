from django.contrib.auth.password_validation import validate_password
from django.core.exceptions import ValidationError
from django.db import IntegrityError, transaction
from rest_framework import serializers

from .models import User


class UserSerializer(serializers.ModelSerializer):
    class Meta:
        model = User
        fields = ('id', 'username', 'first_name', 'last_name', 'email', 'role', 'department')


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

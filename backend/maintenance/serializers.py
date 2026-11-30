from rest_framework import serializers

from facilities.models import Facility, ServiceCategory

from .models import Assignment, MaintenanceRequest, StatusHistory


class StatusHistorySerializer(serializers.ModelSerializer):
    class Meta:
        model = StatusHistory
        fields = ('id', 'previous_status', 'new_status', 'changed_by', 'notes', 'changed_at')


class MaintenanceRequestSerializer(serializers.ModelSerializer):
    facility = serializers.PrimaryKeyRelatedField(
        queryset=Facility.objects.filter(is_active=True, building__is_active=True)
    )
    category = serializers.PrimaryKeyRelatedField(
        queryset=ServiceCategory.objects.filter(is_active=True)
    )
    status_history = StatusHistorySerializer(many=True, read_only=True)

    class Meta:
        model = MaintenanceRequest
        fields = (
            'id', 'reference_number', 'requester', 'facility', 'category', 'title',
            'description', 'priority', 'status', 'preferred_schedule', 'resolved_at',
            'closed_at', 'created_at', 'updated_at', 'status_history',
        )
        read_only_fields = (
            'reference_number', 'requester', 'priority', 'status', 'resolved_at',
            'closed_at', 'created_at', 'updated_at', 'status_history',
        )


class AssignmentSerializer(serializers.ModelSerializer):
    class Meta:
        model = Assignment
        fields = (
            'id', 'request', 'technician', 'assigned_by', 'notes', 'assigned_at',
            'accepted_at', 'completed_at', 'is_active',
        )
        read_only_fields = ('assigned_by', 'assigned_at', 'accepted_at', 'completed_at', 'is_active')

    def validate_technician(self, user):
        if user.role != user.Role.TECHNICIAN or not user.is_active:
            raise serializers.ValidationError('Select an active Technician.')
        return user


class StatusTransitionSerializer(serializers.Serializer):
    status = serializers.ChoiceField(choices=MaintenanceRequest.Status.choices)
    notes = serializers.CharField(required=False, allow_blank=True)

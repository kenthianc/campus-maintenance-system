from rest_framework import serializers

from facilities.models import Facility, ServiceCategory

from .models import Assignment, Attachment, MaintenanceRequest, StatusHistory


class AttachmentSerializer(serializers.ModelSerializer):
    class Meta:
        model = Attachment
        fields = ('id', 'attachment_type', 'caption', 'uploaded_by', 'uploaded_at')
        read_only_fields = fields


class AttachmentUploadSerializer(serializers.Serializer):
    file = serializers.FileField()
    caption = serializers.CharField(max_length=255, required=False, allow_blank=True)

    def validate_file(self, file):
        if file.size > 5 * 1024 * 1024:
            raise serializers.ValidationError('File must be 5 MB or smaller.')
        extension = file.name.rsplit('.', 1)[-1].lower() if '.' in file.name else ''
        signatures = {'png': (b'\x89PNG\r\n\x1a\n',), 'jpg': (b'\xff\xd8\xff',),
                      'jpeg': (b'\xff\xd8\xff',), 'pdf': (b'%PDF-',)}
        prefix = file.read(8)
        file.seek(0)
        if extension not in signatures or not any(prefix.startswith(value) for value in signatures[extension]):
            raise serializers.ValidationError('Upload a PNG, JPEG, or PDF file.')
        return file


class StatusHistorySerializer(serializers.ModelSerializer):
    class Meta:
        model = StatusHistory
        fields = ('id', 'previous_status', 'new_status', 'changed_by', 'notes', 'changed_at')


class MaintenanceRequestSummarySerializer(serializers.ModelSerializer):
    class Meta:
        model = MaintenanceRequest
        fields = ('id', 'reference_number', 'title', 'status', 'priority')
        read_only_fields = fields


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


class MaintenanceRequestDetailSerializer(MaintenanceRequestSerializer):
    building_name = serializers.CharField(source='facility.building.name', read_only=True)
    facility_name = serializers.CharField(source='facility.name', read_only=True)
    facility_code = serializers.CharField(source='facility.code', read_only=True)
    attachments = AttachmentSerializer(many=True, read_only=True)

    class Meta(MaintenanceRequestSerializer.Meta):
        fields = MaintenanceRequestSerializer.Meta.fields + (
            'building_name', 'facility_name', 'facility_code', 'attachments',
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

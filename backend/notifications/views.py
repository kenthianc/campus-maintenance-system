from rest_framework.decorators import action
from rest_framework.response import Response
from rest_framework.viewsets import ReadOnlyModelViewSet

from .models import Notification
from .serializers import NotificationSerializer


class NotificationViewSet(ReadOnlyModelViewSet):
    queryset = Notification.objects.none()
    serializer_class = NotificationSerializer
    filterset_fields = ('is_read',)

    def get_queryset(self):
        if getattr(self, 'swagger_fake_view', False):
            return self.queryset
        return Notification.objects.filter(recipient=self.request.user).order_by('-created_at', '-pk')

    @action(detail=True, methods=('post',), url_path='mark-read')
    def mark_read(self, request, pk=None):
        notification = self.get_object()
        notification.mark_as_read()
        return Response(self.get_serializer(notification).data)

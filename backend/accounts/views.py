from rest_framework.generics import CreateAPIView, RetrieveAPIView
from rest_framework.permissions import AllowAny

from .serializers import RequesterRegistrationSerializer, UserSerializer


class RequesterRegistrationView(CreateAPIView):
    serializer_class = RequesterRegistrationSerializer
    authentication_classes = ()
    permission_classes = (AllowAny,)


class CurrentUserView(RetrieveAPIView):
    serializer_class = UserSerializer

    def get_object(self):
        return self.request.user

from rest_framework.viewsets import ReadOnlyModelViewSet

from .models import Building, Facility, ServiceCategory
from .serializers import BuildingSerializer, FacilitySerializer, ServiceCategorySerializer


class BuildingViewSet(ReadOnlyModelViewSet):
    queryset = Building.objects.filter(is_active=True)
    serializer_class = BuildingSerializer


class FacilityViewSet(ReadOnlyModelViewSet):
    queryset = Facility.objects.filter(is_active=True, building__is_active=True)
    serializer_class = FacilitySerializer
    filterset_fields = ('building',)


class ServiceCategoryViewSet(ReadOnlyModelViewSet):
    queryset = ServiceCategory.objects.filter(is_active=True)
    serializer_class = ServiceCategorySerializer

from rest_framework import permissions, viewsets
from .models import Consultation
from .serializers import ConsultationSerializer


class ConsultationViewSet(viewsets.ModelViewSet):
    serializer_class = ConsultationSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        user = self.request.user
        qs = Consultation.objects.all()
        patient_id = self.request.query_params.get("patient_id")
        if patient_id:
            qs = qs.filter(patient_id=patient_id)
        if not user.is_staff:
            qs = qs.filter(medecin=user)
        return qs

    def perform_create(self, serializer):
        serializer.save(medecin=self.request.user)

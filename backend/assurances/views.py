from rest_framework.generics import ListCreateAPIView, get_object_or_404
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView

from patients.models import Patient
from utilisateurs.permissions import PeutVerifierAssurance
from .models import AssurancePatient
from .serializers import AssuranceSerializer


class AssurancesDuPatient(ListCreateAPIView):
    """US05 : enregistre l'assurance d'un patient et la vérifie aussitôt."""

    serializer_class = AssuranceSerializer
    permission_classes = [IsAuthenticated, PeutVerifierAssurance]

    def get_queryset(self):
        return AssurancePatient.objects.filter(patient_id=self.kwargs["patient_id"]).order_by("-cree_le")

    def perform_create(self, serializer):
        patient = get_object_or_404(Patient, pk=self.kwargs["patient_id"])
        assurance = serializer.save(patient=patient)
        assurance.verifier(self.request.user)


class VerifierAssurance(APIView):
    permission_classes = [IsAuthenticated, PeutVerifierAssurance]

    def post(self, request, pk):
        assurance = get_object_or_404(AssurancePatient, pk=pk)
        assurance.verifier(request.user)
        return Response(AssuranceSerializer(assurance).data)


class StatutAssurance(APIView):
    """Statut de la dernière assurance du patient, ou AUCUNE (affiché à l'accueil)."""

    permission_classes = [IsAuthenticated, PeutVerifierAssurance]

    def get(self, request, patient_id):
        get_object_or_404(Patient, pk=patient_id)
        derniere = AssurancePatient.objects.filter(patient_id=patient_id).order_by("-cree_le").first()
        if not derniere:
            return Response({"statut": "AUCUNE", "message": "Aucune assurance enregistrée."})
        derniere.verifier(request.user)
        return Response({"statut": derniere.statut, "assurance": AssuranceSerializer(derniere).data})

from rest_framework import status, viewsets
from rest_framework.decorators import action
from rest_framework.exceptions import APIException
from rest_framework.generics import get_object_or_404
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response

from caisse.journal import journaliser
from patients.models import Consultation
from utilisateurs.permissions import PeutEnregistrerConsultation
from . import services
from .serializers import ConsultationEntreeSerializer


class ConsultationVerrouillee(APIException):
    status_code = 409
    default_detail = "Une consultation validée ne se modifie pas : elle se corrige par un avenant (RG10)."


class ConsultationViewSet(viewsets.ViewSet):
    """US06 : enregistrer une consultation avec sa date réelle de passage."""

    permission_classes = [IsAuthenticated, PeutEnregistrerConsultation]

    def _consultations(self):
        return Consultation.objects.select_related("visite__patient", "suivi__ticket").order_by("-visite__date_reelle")

    def list(self, request):
        qs = self._consultations()
        patient = request.query_params.get("patient")
        if patient:
            qs = qs.filter(visite__patient_id=patient)
        return Response([services.representer(c) for c in qs])

    def create(self, request):
        serializer = ConsultationEntreeSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        consultation = services.creer_consultation(serializer.validated_data, request.user)
        journaliser(request, "CREATION_CONSULTATION",
                    f"Consultation {consultation.pk} du patient {consultation.visite.patient.numero_dossier}.")
        return Response(services.representer(consultation), status=status.HTTP_201_CREATED)

    def retrieve(self, request, pk=None):
        return Response(services.representer(get_object_or_404(self._consultations(), pk=pk)))

    def partial_update(self, request, pk=None):
        consultation = get_object_or_404(self._consultations(), pk=pk)
        if consultation.statut == services.VALIDEE:
            raise ConsultationVerrouillee()
        serializer = ConsultationEntreeSerializer(data=request.data, partial=True)
        serializer.is_valid(raise_exception=True)
        services.mettre_a_jour(consultation, serializer.validated_data)
        return Response(services.representer(consultation))

    @action(detail=True, methods=["post"])
    def valider(self, request, pk=None):
        consultation = get_object_or_404(self._consultations(), pk=pk)
        services.valider(consultation)
        journaliser(request, "VALIDATION_CONSULTATION", f"Validation de la consultation {consultation.pk}.")
        return Response(services.representer(consultation))

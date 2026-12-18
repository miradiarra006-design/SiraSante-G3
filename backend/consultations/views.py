from rest_framework import status, viewsets
from rest_framework.decorators import action
from rest_framework.exceptions import APIException
from rest_framework.generics import ListAPIView, get_object_or_404
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response

from caisse.journal import journaliser
from patients.models import Consultation
from django.utils import timezone
from rest_framework.views import APIView

from utilisateurs.permissions import PeutEnregistrerConsultation, PeutVoirConflits
from . import services
from .models import ConflitSync, SuiviConsultation
from .serializers import ConflitSerializer, ConsultationEntreeSerializer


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


class SynchroniserConsultations(APIView):
    """US07 : reçoit {"consultations": [...]} envoyé par l'appareil au retour du réseau.

    - uuid inconnu : la consultation est créée (marquée hors ligne).
    - uuid connu, version identique : déjà synchronisée, rien à faire.
    - uuid connu, versions différentes : la dernière modification gagne (RG12) et le
      conflit est enregistré pour le responsable médical.
    - consultation déjà validée sur le serveur : version de l'appareil ignorée (RG10).
    Renvoyer deux fois le même lot ne crée jamais de doublon."""

    permission_classes = [IsAuthenticated, PeutEnregistrerConsultation]

    def post(self, request):
        elements = request.data.get("consultations", [])
        if not isinstance(elements, list):
            return Response({"detail": "Le champ « consultations » doit être une liste."}, status=400)
        return Response({"resultats": [self._traiter(item, request.user) for item in elements]})

    def _conflit(self, suivi, detail):
        ConflitSync.objects.create(entite="Consultation", objet_uuid=suivi.uuid, detail=detail)

    def _traiter(self, item, utilisateur):
        uid = item.get("uuid")
        suivi = SuiviConsultation.objects.filter(uuid=uid).select_related("consultation").first() if uid else None

        if suivi is None:
            serializer = ConsultationEntreeSerializer(data=item)
            if not serializer.is_valid():
                return {"uuid": uid, "statut": "erreur", "detail": serializer.errors}
            services.creer_consultation(serializer.validated_data, utilisateur, hors_ligne=True)
            return {"uuid": uid, "statut": "cree"}

        serializer = ConsultationEntreeSerializer(data=item, partial=True)
        if not serializer.is_valid():
            return {"uuid": uid, "statut": "erreur", "detail": serializer.errors}
        modif_client = serializer.validated_data.get("modifie_le")

        if modif_client and modif_client == suivi.modifie_le:
            return {"uuid": uid, "statut": "ignore", "detail": "Déjà synchronisée."}
        if suivi.consultation.statut == services.VALIDEE:
            self._conflit(suivi, "Consultation déjà validée sur le serveur : version de l'appareil ignorée.")
            return {"uuid": uid, "statut": "ignore", "detail": "Consultation déjà validée (RG10)."}
        if modif_client and modif_client > suivi.modifie_le:
            services.mettre_a_jour(suivi.consultation, serializer.validated_data)
            self._conflit(suivi, "Modifiée sur le serveur et sur l'appareil : la version de l'appareil, plus récente, est conservée.")
            return {"uuid": uid, "statut": "mis_a_jour"}
        self._conflit(suivi, "Modifiée sur le serveur et sur l'appareil : la version du serveur, plus récente, est conservée.")
        return {"uuid": uid, "statut": "ignore", "detail": "La version du serveur est plus récente."}


class ConflitsListe(ListAPIView):
    """RG12 : conflits de synchronisation à consulter par le responsable médical."""

    queryset = ConflitSync.objects.order_by("-date_detection")
    serializer_class = ConflitSerializer
    permission_classes = [IsAuthenticated, PeutVoirConflits]

from rest_framework import generics
from rest_framework.permissions import IsAuthenticated, BasePermission

from .models import Patient
from .serializers import (
    PatientSerializer,
    DossierMedicalSerializer,
)
from utilisateurs.permissions import PeutConsulterDossierMedical


# ==========================================
# PERMISSION : AGENT D'ACCUEIL — US04
# ==========================================

class EstAgentAccueil(BasePermission):
    """
    Autorise uniquement les agents d'accueil
    à enregistrer les patients.
    """

    message = "Seul un agent d'accueil peut enregistrer un patient."

    def has_permission(self, request, view):
        utilisateur = request.user

        if not utilisateur or not utilisateur.is_authenticated:
            return False

        return utilisateur.groups.filter(
            name="Agent d'accueil"
        ).exists()


# ==========================================
# ENREGISTREMENT PATIENT — US04
# ==========================================

class EnregistrerPatientView(generics.CreateAPIView):
    """
    API permettant à un agent d'accueil
    d'enregistrer un nouveau patient.
    """

    queryset = Patient.objects.all()
    serializer_class = PatientSerializer

    permission_classes = [
        IsAuthenticated,
        EstAgentAccueil,
    ]
# ==========================================
# LISTE DES PATIENTS — US02
# ==========================================

class ListePatientsMedicalView(generics.ListAPIView):
    """
    Liste des patients accessible aux médecins
    et aux sages-femmes.
    """

    queryset = Patient.objects.all().order_by('-date_creation')
    serializer_class = PatientSerializer

    permission_classes = [
        IsAuthenticated,
        PeutConsulterDossierMedical,
    ]

# ==========================================
# CONSULTATION DOSSIER MÉDICAL — US02
# ==========================================

class ConsulterDossierMedicalView(generics.RetrieveAPIView):
    """
    API permettant aux médecins et sages-femmes
    autorisés de consulter un dossier médical.
    """

    queryset = Patient.objects.prefetch_related(
        'visites__consultation__prescriptions__lignes'
    )

    serializer_class = DossierMedicalSerializer

    permission_classes = [
        IsAuthenticated,
        PeutConsulterDossierMedical,
    ]
from django.db.models import Max, Q
from rest_framework import generics
from rest_framework.permissions import IsAuthenticated

from .models import Patient
from .serializers import (
    PatientSerializer,
    DossierMedicalSerializer,
)
from utilisateurs.permissions import (
    PeutConsulterDossierMedical,
    PeutConsulterListePatients,
    PeutEnregistrerPatient,
    PeutRechercherPatient,
)


# ==========================================
# ENREGISTREMENT PATIENT — US04
# ==========================================

class EnregistrerPatientView(generics.CreateAPIView):
    """
    API permettant à un agent d'accueil (ou à l'administrateur)
    d'enregistrer un nouveau patient.
    """

    queryset = Patient.objects.all()
    serializer_class = PatientSerializer

    permission_classes = [
        IsAuthenticated,
        PeutEnregistrerPatient,
    ]
# ==========================================
# LISTE DES PATIENTS — US02
# ==========================================

class ListePatientsMedicalView(generics.ListAPIView):
    """
    Liste des patients accessible aux médecins
    et aux sages-femmes.
    """

    queryset = Patient.objects.annotate(
        date_derniere_consultation=Max(
            'visites__date_reelle',
            filter=Q(visites__consultation__isnull=False),
        )
    ).order_by('-date_creation')
    serializer_class = PatientSerializer

    permission_classes = [
        IsAuthenticated,
        PeutConsulterListePatients,
    ]

# ==========================================
# CONSULTATION DOSSIER MÉDICAL — US02
# ==========================================

class ConsulterDossierMedicalView(generics.RetrieveAPIView):
    """
    API permettant aux médecins, sages-femmes et infirmiers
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


# ==========================================
# RECHERCHE DES PATIENTS — US03
# ==========================================

class RechercherPatientView(generics.ListAPIView):

    serializer_class = PatientSerializer

    permission_classes = [
        IsAuthenticated,
        PeutRechercherPatient,
    ]

    def get_queryset(self):
        recherche = self.request.query_params.get(
            'q', ''
        ).strip()

        if not recherche:
            return Patient.objects.none()

        termes = recherche.split()
        queryset = Patient.objects.all()

        for terme in termes:
            queryset = queryset.filter(
                Q(nom__icontains=terme)
                | Q(prenom__icontains=terme)
                | Q(telephone__icontains=terme)
                | Q(autre_contact__icontains=terme)
                | Q(numero_dossier__icontains=terme)
            )

        return queryset.order_by('nom', 'prenom')
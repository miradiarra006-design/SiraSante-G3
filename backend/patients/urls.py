from django.urls import path
from .views import (
    ListePatientsMedicalView,
    EnregistrerPatientView,
    ConsulterDossierMedicalView,
    RechercherPatientView,
)

urlpatterns = [
    # US02 : Liste des patients
    path(
        'patients/',
        ListePatientsMedicalView.as_view(),
        name='liste-patients-medical'
    ),

    # US02 : Consulter un dossier médical
    path(
        'patients/<int:pk>/dossier/',
        ConsulterDossierMedicalView.as_view(),
        name='consulter-dossier-medical'
    ),

    # US03 : Rechercher un patient
    path(
        'patients/recherche/',
        RechercherPatientView.as_view(),
        name='rechercher-patient'
    ),

    # US04 : Enregistrer un patient
    path(
        'patients/enregistrer/',
        EnregistrerPatientView.as_view(),
        name='enregistrer-patient'
    ),
]
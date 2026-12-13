from django.urls import path
from .views import (
    EnregistrerPatientView,
    ConsulterDossierMedicalView,
)

urlpatterns = [
    # US02 : Consulter un dossier médical
    path(
        'patients/<int:pk>/dossier/',
        ConsulterDossierMedicalView.as_view(),
        name='consulter-dossier-medical'
    ),
]
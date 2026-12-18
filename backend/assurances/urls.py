from django.urls import path

from .views import AssurancesDuPatient, StatutAssurance, VerifierAssurance

urlpatterns = [
    path("patients/<int:patient_id>/assurances/", AssurancesDuPatient.as_view(), name="assurances-patient"),
    path("patients/<int:patient_id>/assurance-statut/", StatutAssurance.as_view(), name="assurance-statut"),
    path("assurances/<int:pk>/verifier/", VerifierAssurance.as_view(), name="assurance-verifier"),
]

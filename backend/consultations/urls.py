from django.urls import include, path
from rest_framework.routers import DefaultRouter

from .views import ConflitsListe, ConsultationViewSet, SynchroniserConsultations

router = DefaultRouter()
router.register("consultations", ConsultationViewSet, basename="consultation")

urlpatterns = [
    # avant le routeur, sinon « synchroniser » serait pris pour un identifiant
    path("consultations/synchroniser/", SynchroniserConsultations.as_view(), name="consultations-synchroniser"),
    path("conflits/", ConflitsListe.as_view(), name="conflits"),
    path("", include(router.urls)),
]

from django.urls import include, path

from rest_framework.routers import DefaultRouter
from .views import (
    TarifListe,
    TicketViewSet,
    SessionCaisseViewSet,

)


router = DefaultRouter()

router.register(
    "tickets",
    TicketViewSet,
    basename="ticket"
)

router.register(
    "sessions",
    SessionCaisseViewSet,
    basename="session-caisse"
)


urlpatterns = [
    path(
        "tarifs/",
        TarifListe.as_view(),
        name="tarifs"
    ),

    path(
        "",
        include(router.urls)
    )
]

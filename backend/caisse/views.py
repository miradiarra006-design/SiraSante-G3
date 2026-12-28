from django.db import transaction, IntegrityError
from django.db.models import F, Sum
from django.utils import timezone
from rest_framework import mixins, status, viewsets
from rest_framework.decorators import action
from rest_framework.exceptions import ValidationError
from rest_framework.generics import ListAPIView, get_object_or_404
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response

from utilisateurs.permissions import (
    PeutCreerTicket,
    PeutEncaisser,
    PeutDeclarerUrgence,
    permission_module
)
from utilisateurs.roles import MODULE_CAISSE
from .journal import journaliser
from .models import (
    Tarif,
    Ticket,
    Paiement,
    SessionCaisse,
    MouvementCaisse,
    HistoriqueModification,
)
from .serializers import (
    PaiementSerializer,
    TarifSerializer,
    TicketSerializer,
    SessionCaisseSerializer,
    MouvementCaisseSerializer,
    MouvementOperationSerializer,
    ClotureCaisseSerializer,
    TicketModificationSerializer,
    MouvementModificationSerializer,
)
import calendar
from .tarifs import age_en_annees, categorie_pour
from datetime import datetime, time
from io import BytesIO
from django.http import HttpResponse
from reportlab.lib import colors
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import getSampleStyleSheet
from reportlab.lib.units import cm
from reportlab.platypus import (
    SimpleDocTemplate,
    Paragraph,
    Spacer,
    Table,
    TableStyle
)
class TarifListe(ListAPIView):
    """RG04 : tarifs en vigueur."""

    queryset = Tarif.objects.filter(actif=True)

    serializer_class = TarifSerializer

    permission_classes = [
        IsAuthenticated,
        PeutCreerTicket
    ]


class TicketViewSet(
    mixins.CreateModelMixin,
    mixins.ListModelMixin,
    mixins.RetrieveModelMixin,
    viewsets.GenericViewSet
):
    """US12 à US14 : gestion des tickets et paiements."""

    queryset = Ticket.objects.select_related(
        "tarif",
        "patient"
    ).prefetch_related("paiements").order_by("-date_creation")

    serializer_class = TicketSerializer

    permission_classes = [
        IsAuthenticated,
        PeutCreerTicket
    ]

    def get_queryset(self):

        qs = super().get_queryset()

        patient = self.request.query_params.get("patient")

        statut = self.request.query_params.get("statut")

        if patient:
            qs = qs.filter(patient_id=patient)

        if statut:
            qs = qs.filter(statut=statut)

        return qs

    def perform_create(self, serializer):

        ticket = serializer.save()

        if ticket.urgence:

            action_journal = "CREATION_TICKET_URGENCE"

            description = (
                f"Ticket urgent {ticket.numero} de "
                f"{ticket.montant_applique} FCFA pour le patient "
                f"{ticket.patient.numero_dossier}."
            )

        else:

            action_journal = "CREATION_TICKET"

            description = (
                f"Ticket {ticket.numero} de "
                f"{ticket.montant_applique} FCFA pour le patient "
                f"{ticket.patient.numero_dossier}."
            )

        journaliser(
            self.request,
            action_journal,
            description
        )

    def get_permissions(self):

        if self.action == "payer":

            return [
                IsAuthenticated(),
                PeutEncaisser()
            ]

        if self.action == "create":

            urgence = str(
                self.request.data.get("urgence", False)
            ).lower() in ("true", "1", "yes")

            if urgence:

                return [
                    IsAuthenticated(),
                    PeutDeclarerUrgence()
                ]
        if self.action == "modifier":
            return [
                IsAuthenticated(),
                permission_module(MODULE_CAISSE)(),
            ]    

        return super().get_permissions()

    @action(detail=True, methods=["post"])
    def payer(self, request, pk=None):
        """Enregistre le paiement et comptabilise les espèces."""

        with transaction.atomic():

            ticket = get_object_or_404(
                Ticket.objects.select_for_update(),
                pk=pk
            )

            serializer = PaiementSerializer(
                data=request.data,
                context={"ticket": ticket}
            )

            serializer.is_valid(raise_exception=True)

            mode = serializer.validated_data.get(
                "mode",
                Paiement.Mode.ESPECES
            )

            session = None

            # Un paiement en espèces doit être rattaché
            # à une session de caisse ouverte.
            if mode == Paiement.Mode.ESPECES:

                session = get_object_or_404(
                    SessionCaisse.objects.select_for_update(),
                    statut=SessionCaisse.Statut.OUVERTE
                )

            paiement = serializer.save(
                ticket=ticket,
                recu_par=request.user
            )

            ticket.statut = Ticket.Statut.PAYE

            ticket.save(update_fields=["statut"])

            # Les espèces deviennent automatiquement
            # une entrée dans la caisse.
            if session:

                MouvementCaisse.objects.create(
                    session=session,
                    type=MouvementCaisse.Type.ENTREE,
                    montant=paiement.montant,
                    motif=f"Paiement du ticket {ticket.numero}",
                    effectuePar=request.user,
                    paiement=paiement
                )

                SessionCaisse.objects.filter(
                    pk=session.pk
                ).update(
                    totalEntrees=F("totalEntrees") + paiement.montant,
                    soldeFinalTheorique=(
                        F("soldeFinalTheorique") + paiement.montant
                    )
                )

        journaliser(
            request,
            "PAIEMENT_TICKET",
            (
                f"Paiement de {paiement.montant} FCFA "
                f"({paiement.mode}) du ticket {ticket.numero}."
            )
        )

        if session:

            journaliser(
                request,
                "ENTREE_CAISSE",
                (
                    f"Entrée automatique de {paiement.montant} FCFA "
                    f"pour le paiement du ticket {ticket.numero}."
                )
            )

        ticket.refresh_from_db()

        return Response(
            TicketSerializer(ticket).data,
            status=status.HTTP_201_CREATED
        )
    @action(detail=True, methods=["patch"], url_path="modifier")
    def modifier(self, request, pk=None):
        """
        US17 : Modifier un ticket avec justification.

        - Ticket non payé : modification du service et du tarif.
        - Ticket payé : correction financière automatique.
        - Une augmentation entraîne un nouvel encaissement.
        - Une diminution entraîne un remboursement.
        """

        serializer = TicketModificationSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        service = serializer.validated_data["service"]
        justification = serializer.validated_data["justification"]

        with transaction.atomic():


            ticket = get_object_or_404(
    Ticket.objects.select_for_update().select_related(
        "patient",
        "tarif",
    ),
    pk=pk,
)

           

            if ticket.statut == Ticket.Statut.ANNULE:
                raise ValidationError(
                    "Un ticket annulé ne peut pas être modifié."
                )

            # Anciennes valeurs pour l'historique.
            anciennes_valeurs = {
                "service": ticket.tarif.categorie,
                "tarif": ticket.tarif.libelle,
                "montant_applique": ticket.montant_applique,
                "statut": ticket.statut,
            }

            # Déterminer le nouveau tarif selon le patient et le service.
            categorie = categorie_pour(
                service,
                age_en_annees(ticket.patient),
            )

            nouveau_tarif = Tarif.objects.filter(
                categorie=categorie,
                actif=True,
            ).first()

            if nouveau_tarif is None:
                raise ValidationError(
                    "Aucun tarif actif n'est disponible pour ce service."
                )

            ancien_montant = ticket.montant_applique
            nouveau_montant = nouveau_tarif.montant
            # Calculer le montant réellement payé par le patient.
            total_paye = (
            ticket.paiements.aggregate(
            total=Sum("montant")
        )["total"] or 0
)


            if (
                ticket.tarif_id == nouveau_tarif.id
                and ancien_montant == nouveau_montant
            ):
                raise ValidationError(
                    "Le ticket possède déjà ce service et ce tarif."
                )

            # Cas 1 : ticket déjà payé.
            if ticket.statut == Ticket.Statut.PAYE:

                difference = nouveau_montant - total_paye

                # Une correction financière nécessite une session ouverte.
                session = None

                if difference != 0:
                    session = SessionCaisse.objects.select_for_update().filter(
                        statut=SessionCaisse.Statut.OUVERTE
                    ).first()

                    if session is None:
                        raise ValidationError(
                            "Aucune session de caisse ouverte. "
                            "La correction financière est impossible."
                        )

                # Cas 1A : le nouveau montant est supérieur.
                # Le patient doit payer la différence.
                if difference > 0:

                    paiement = Paiement.objects.create(
                        ticket=ticket,
                        montant=difference,
                        mode=Paiement.Mode.ESPECES,
                        recu_par=request.user,
                    )

                    MouvementCaisse.objects.create(
                        session=session,
                        type=MouvementCaisse.Type.ENTREE,
                        montant=difference,
                        motif=(
                            f"Complément de paiement du ticket "
                            f"{ticket.numero}"
                        ),
                        effectuePar=request.user,
                        paiement=paiement,
                    )

                    session.totalEntrees += difference

                # Cas 1B : le nouveau montant est inférieur.
                # Le centre doit rembourser la différence.
                elif difference < 0:

                    remboursement = abs(difference)

                    # Vérifier qu'un paiement Mobile Money n'est pas
                    # remboursé à tort en espèces.
                    modes = set(
                        ticket.paiements.values_list("mode", flat=True)
                    )

                    if Paiement.Mode.MOBILE_MONEY in modes:
                        raise ValidationError(
                            "Ce ticket comporte un paiement Mobile Money. "
                            "Le remboursement doit être traité par "
                            "le mécanisme Mobile Money correspondant."
                        )

                    solde_disponible = (
                        session.soldeInitial
                        + session.totalEntrees
                        - session.totalSorties
                    )

                    if remboursement > solde_disponible:
                        raise ValidationError(
                            "Le solde disponible est insuffisant "
                            "pour effectuer ce remboursement."
                        )

                    MouvementCaisse.objects.create(
                        session=session,
                        type=MouvementCaisse.Type.SORTIE,
                        montant=remboursement,
                        motif=(
                            f"Remboursement suite à la correction "
                            f"du ticket {ticket.numero}"
                        ),
                        effectuePar=request.user,
                    )

                    session.totalSorties += remboursement

                # Recalcul du solde théorique de la session.
                if session is not None and difference != 0:

                    session.soldeFinalTheorique = (
                        session.soldeInitial
                        + session.totalEntrees
                        - session.totalSorties
                    )

                    session.save(
                        update_fields=[
                            "totalEntrees",
                            "totalSorties",
                            "soldeFinalTheorique",
                        ]
                    )

                # Le ticket reste payé après régularisation.
                ticket.tarif = nouveau_tarif
                ticket.montant_applique = nouveau_montant
                ticket.save(
                    update_fields=[
                        "tarif",
                        "montant_applique",
                    ]
                )

            # Cas 2 : ticket non payé.
            else:

                ticket.tarif = nouveau_tarif
                ticket.montant_applique = nouveau_montant

                if nouveau_montant == 0:
                    ticket.statut = Ticket.Statut.PAYE

                ticket.save(
                    update_fields=[
                        "tarif",
                        "montant_applique",
                        "statut",
                    ]
                )

            nouvelles_valeurs = {
                "service": ticket.tarif.categorie,
                "tarif": ticket.tarif.libelle,
                "montant_applique": ticket.montant_applique,
                "statut": ticket.statut,
            }

            # Enregistrement de l'historique.
            HistoriqueModification.objects.create(
                type_element=HistoriqueModification.TypeElement.TICKET,
                ticket=ticket,
                anciennes_valeurs=anciennes_valeurs,
                nouvelles_valeurs=nouvelles_valeurs,
                justification=justification,
                effectuePar=request.user,
            )

            journaliser(
                request,
                "MODIFICATION_TICKET",
                (
                    f"Modification du ticket {ticket.numero}. "
                    f"Justification : {justification}"
                ),
            )

        return Response(
            TicketSerializer(ticket, context={"request": request}).data,
            status=status.HTTP_200_OK,
        )


class SessionCaisseViewSet(
    mixins.CreateModelMixin,
    mixins.ListModelMixin,
    mixins.RetrieveModelMixin,
    viewsets.GenericViewSet
):
    """US15 et US16 : gestion des sessions de caisse."""

    queryset = SessionCaisse.objects.all()

    serializer_class = SessionCaisseSerializer

    permission_classes = [
        IsAuthenticated,
        permission_module(MODULE_CAISSE)
    ]

    def get_queryset(self):

        return SessionCaisse.objects.all().order_by(
            "-dateOuverture"
        )

    def create(self, request, *args, **kwargs):
        """US15 : ouverture d'une nouvelle session."""

        serializer = self.get_serializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        solde_initial = serializer.validated_data["soldeInitial"]

        try:

            with transaction.atomic():

                session_existante = SessionCaisse.objects.filter(
                    statut=SessionCaisse.Statut.OUVERTE
                ).exists()

                if session_existante:

                    raise ValidationError({
                        "session": (
                            "Une session de caisse est déjà ouverte. "
                            "Veuillez la clôturer avant d'en ouvrir une autre."
                        )
                    })

                session = serializer.save(
                    dateOuverture=timezone.now(),
                    dateCloture=None,
                    totalEntrees=0,
                    totalSorties=0,
                    soldeFinalTheorique=solde_initial,
                    soldeFinalReel=None,
                    ecart=None,
                    motifEcart="",
                    statut=SessionCaisse.Statut.OUVERTE
                )

        except IntegrityError:

            raise ValidationError({
                "session": (
                    "Une session de caisse vient d'être ouverte "
                    "par un autre utilisateur."
                )
            })

        journaliser(
            request,
            "OUVERTURE_CAISSE",
            (
                f"Ouverture de la caisse avec un solde initial "
                f"de {session.soldeInitial} FCFA. "
                f"Session numéro {session.id}."
            )
        )

        return Response(
            self.get_serializer(session).data,
            status=status.HTTP_201_CREATED
        )

    @action(detail=True, methods=["post"])
    def entree(self, request, pk=None):
        """US16 : enregistre une entrée manuelle."""

        with transaction.atomic():

            session = get_object_or_404(
                SessionCaisse.objects.select_for_update(),
                pk=pk
            )

            if session.statut != SessionCaisse.Statut.OUVERTE:

                raise ValidationError(
                    "Impossible d'ajouter une entrée : la caisse est fermée."
                )

            serializer = MouvementOperationSerializer(
                data=request.data
            )

            serializer.is_valid(raise_exception=True)

            montant = serializer.validated_data["montant"]
            motif = serializer.validated_data["motif"]

            mouvement = MouvementCaisse.objects.create(
                session=session,
                type=MouvementCaisse.Type.ENTREE,
                montant=montant,
                motif=motif,
                effectuePar=request.user
            )

            SessionCaisse.objects.filter(
                pk=session.pk
            ).update(
                totalEntrees=F("totalEntrees") + montant,
                soldeFinalTheorique=F("soldeFinalTheorique") + montant
            )

        journaliser(
            request,
            "ENTREE_CAISSE",
            (
                f"Entrée de {montant} FCFA dans la session "
                f"{session.id}. Motif : {motif}."
            )
        )

        return Response(
            MouvementCaisseSerializer(mouvement).data,
            status=status.HTTP_201_CREATED
        )

    @action(detail=True, methods=["post"])
    def sortie(self, request, pk=None):
        """US16 : enregistre une sortie ou dépense."""

        with transaction.atomic():

            session = get_object_or_404(
                SessionCaisse.objects.select_for_update(),
                pk=pk
            )

            if session.statut != SessionCaisse.Statut.OUVERTE:

                raise ValidationError(
                    "Impossible d'ajouter une sortie : la caisse est fermée."
                )

            serializer = MouvementOperationSerializer(
                data=request.data
            )

            serializer.is_valid(raise_exception=True)

            montant = serializer.validated_data["montant"]
            motif = serializer.validated_data["motif"]

            solde_disponible = (
                session.soldeInitial
                + session.totalEntrees
                - session.totalSorties
            )

            if montant > solde_disponible:

                raise ValidationError({
                    "montant": (
                        f"Solde insuffisant. "
                        f"Solde disponible : {solde_disponible} FCFA."
                    )
                })

            mouvement = MouvementCaisse.objects.create(
                session=session,
                type=MouvementCaisse.Type.SORTIE,
                montant=montant,
                motif=motif,
                effectuePar=request.user
            )

            SessionCaisse.objects.filter(
                pk=session.pk
            ).update(
                totalSorties=F("totalSorties") + montant,
                soldeFinalTheorique=F("soldeFinalTheorique") - montant
            )

        journaliser(
            request,
            "SORTIE_CAISSE",
            (
                f"Sortie de {montant} FCFA de la session "
                f"{session.id}. Motif : {motif}."
            )
        )

        return Response(
            MouvementCaisseSerializer(mouvement).data,
            status=status.HTTP_201_CREATED
        )

    @action(detail=True, methods=["get"])
    def mouvements(self, request, pk=None):
        """US16 : consulte les mouvements d'une session."""

        session = self.get_object()

        mouvements = session.mouvements.select_related(
            "effectuePar",
            "paiement"
        ).all()

        serializer = MouvementCaisseSerializer(
            mouvements,
            many=True
        )

        return Response(serializer.data)

    @action(detail=True, methods=["post"])
    def cloturer(self, request, pk=None):
        """US16 : clôture une session de caisse."""

        with transaction.atomic():

            session = get_object_or_404(
                SessionCaisse.objects.select_for_update(),
                pk=pk
            )

            if session.statut != SessionCaisse.Statut.OUVERTE:

                raise ValidationError(
                    "Cette session de caisse est déjà fermée."
                )

            serializer = ClotureCaisseSerializer(
                data=request.data
            )

            serializer.is_valid(raise_exception=True)

            solde_reel = serializer.validated_data["soldeFinalReel"]

            motif = (
                serializer.validated_data.get("motifEcart", "").strip()
            )

            solde_theorique = (
                session.soldeInitial
                + session.totalEntrees
                - session.totalSorties
            )

            ecart = solde_reel - solde_theorique

            if ecart != 0 and not motif:

                raise ValidationError({
                    "motifEcart": (
                        "Le motif de l'écart est obligatoire "
                        "lorsque le solde réel est différent du solde théorique."
                    )
                })

            session.soldeFinalTheorique = solde_theorique
            session.soldeFinalReel = solde_reel
            session.ecart = ecart
            session.motifEcart = motif
            session.dateCloture = timezone.now()
            session.statut = SessionCaisse.Statut.FERMEE

            session.save(
                update_fields=[
                    "soldeFinalTheorique",
                    "soldeFinalReel",
                    "ecart",
                    "motifEcart",
                    "dateCloture",
                    "statut"
                ]
            )

        journaliser(
            request,
            "CLOTURE_CAISSE",
            (
                f"Clôture de la session {session.id}. "
                f"Solde théorique : {solde_theorique} FCFA. "
                f"Solde réel : {solde_reel} FCFA. "
                f"Écart : {ecart} FCFA. "
                f"Motif : {motif or 'Aucun'}."
            )
        )

        return Response(
            self.get_serializer(session).data,
            status=status.HTTP_200_OK
        )
    @action(
        detail=True,
        methods=["patch"],
        url_path="modifier-mouvement/(?P<mouvement_id>[^/.]+)",
    )
    def modifier_mouvement(self, request, pk=None, mouvement_id=None):
        """
        US17 : Modifier un mouvement manuel de caisse.

        Les mouvements liés à un paiement ne peuvent pas être
        modifiés directement.
        Une session clôturée ne peut jamais être modifiée.
        """

        serializer = MouvementModificationSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        donnees = serializer.validated_data
        justification = donnees["justification"]

        with transaction.atomic():

            session = SessionCaisse.objects.select_for_update().filter(
                pk=pk
            ).first()

            if session is None:
                raise ValidationError(
                    "Session de caisse introuvable."
                )

            if session.statut != SessionCaisse.Statut.OUVERTE:
                raise ValidationError(
                    "Impossible de modifier un mouvement "
                    "d'une session clôturée."
                )

            mouvement = MouvementCaisse.objects.select_for_update().filter(
                pk=mouvement_id,
                session=session,
            ).first()

            if mouvement is None:
                raise ValidationError(
                    "Mouvement introuvable dans cette session."
                )

            # Les mouvements automatiques liés aux paiements
            # doivent être corrigés via le ticket correspondant.
            if mouvement.paiement_id is not None:
                raise ValidationError(
                    "Ce mouvement est lié à un paiement. "
                    "Il ne peut pas être modifié directement."
                )

            anciennes_valeurs = {
                "type": mouvement.type,
                "montant": mouvement.montant,
                "motif": mouvement.motif,
            }

            ancien_montant = mouvement.montant
            nouveau_montant = donnees.get(
                "montant",
                ancien_montant,
            )

            difference = nouveau_montant - ancien_montant

            # Calcul du solde avant correction.
            solde_disponible = (
                session.soldeInitial
                + session.totalEntrees
                - session.totalSorties
            )

            # Calcul de l'impact de la modification sur le solde.
            if mouvement.type == MouvementCaisse.Type.ENTREE:
               nouveau_solde = solde_disponible + difference
            else:
                 nouveau_solde = solde_disponible - difference

# Empêcher toute correction qui rendrait le solde négatif.
            if nouveau_solde < 0:
              raise ValidationError(
        "Cette modification rendrait le solde de la caisse négatif."
    )

            # Corriger les totaux selon le type de mouvement.
            if mouvement.type == MouvementCaisse.Type.ENTREE:

                session.totalEntrees += difference

            else:

                session.totalSorties += difference

            # Modifier les informations du mouvement.
            mouvement.montant = nouveau_montant

            if "motif" in donnees:
                mouvement.motif = donnees["motif"]

            mouvement.save(
                update_fields=[
                    "montant",
                    "motif",
                ]
            )

            # Recalculer le solde théorique.
            session.soldeFinalTheorique = (
                session.soldeInitial
                + session.totalEntrees
                - session.totalSorties
            )

            session.save(
                update_fields=[
                    "totalEntrees",
                    "totalSorties",
                    "soldeFinalTheorique",
                ]
            )

            nouvelles_valeurs = {
                "type": mouvement.type,
                "montant": mouvement.montant,
                "motif": mouvement.motif,
            }

            # Conserver l'historique de la correction.
            HistoriqueModification.objects.create(
                type_element=HistoriqueModification.TypeElement.MOUVEMENT,
                mouvement=mouvement,
                anciennes_valeurs=anciennes_valeurs,
                nouvelles_valeurs=nouvelles_valeurs,
                justification=justification,
                effectuePar=request.user,
            )

            journaliser(
                request,
                "MODIFICATION_MOUVEMENT",
                (
                    f"Modification du mouvement {mouvement.id}. "
                    f"Justification : {justification}"
                ),
            )

        return Response(
            {
                "message": "Mouvement modifié avec succès.",
                "mouvement": MouvementCaisseSerializer(mouvement).data,
                "session": SessionCaisseSerializer(session).data,
            },
            status=status.HTTP_200_OK,
        )

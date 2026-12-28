from django.db import transaction
from django.db.models import Sum
from django.utils import timezone
from rest_framework.exceptions import ValidationError

from audit.models import JournalAudit

from .models import (
    Commande,
    LigneCommande,
    ReceptionCommande,
    LigneReception,
    StockMedicament,
)


@transaction.atomic
def enregistrer_reception(
    commande_id,
    lignes_data,
    utilisateur,
    observation="",
    adresse_ip=None,
):
    """
    US09 : enregistrer une réception partielle ou totale
    et actualiser automatiquement le stock.
    """

    # Verrouiller la commande pour éviter les réceptions simultanées.
    try:
        commande = Commande.objects.select_for_update().get(
            pk=commande_id
        )
    except Commande.DoesNotExist:
        raise ValidationError("Cette commande n'existe pas.")

    if commande.statut in (
        Commande.Statut.ANNULEE,
        Commande.Statut.RECUE,
    ):
        raise ValidationError(
            "Cette commande ne peut plus être réceptionnée."
        )

    if not lignes_data:
        raise ValidationError(
            "La réception doit contenir au moins un médicament."
        )

    # Vérifier les doublons dans la réception.
    identifiants = [
        ligne["ligne_commande"].pk
        for ligne in lignes_data
    ]

    if len(identifiants) != len(set(identifiants)):
        raise ValidationError(
            "Une ligne de commande ne peut apparaître "
            "qu'une seule fois dans une réception."
        )

    # Vérifier les quantités avant toute modification.
    lignes_valides = []

    for donnee in lignes_data:
        ligne_id = donnee["ligne_commande"].pk
        quantite = donnee["quantite_recue"]

        if quantite <= 0:
            raise ValidationError(
                "La quantité reçue doit être supérieure à zéro."
            )

        try:
            ligne_commande = (
                LigneCommande.objects.select_for_update()
                .get(pk=ligne_id, commande=commande)
            )
        except LigneCommande.DoesNotExist:
            raise ValidationError(
                "Une ligne de réception ne correspond pas "
                "à cette commande."
            )

        deja_recue = (
            LigneReception.objects.filter(
                ligne_commande=ligne_commande
            ).aggregate(total=Sum("quantite_recue"))["total"]
            or 0
        )

        reste_a_recevoir = ligne_commande.quantite - deja_recue

        if quantite > reste_a_recevoir:
            raise ValidationError(
                f"Quantité excessive pour "
                f"{ligne_commande.medicament.nom}. "
                f"Reste à recevoir : {reste_a_recevoir}."
            )

        lignes_valides.append(
            (ligne_commande, quantite)
        )

    # Créer la réception.
    reception = ReceptionCommande.objects.create(
        commande=commande,
        receptionnee_par=utilisateur,
        observation=observation,
    )

    # Enregistrer les lignes et actualiser le stock.
    for ligne_commande, quantite in lignes_valides:

        LigneReception.objects.create(
            reception=reception,
            ligne_commande=ligne_commande,
            quantite_recue=quantite,
        )

        stock, _ = StockMedicament.objects.get_or_create(
            medicament=ligne_commande.medicament,
            defaults={"quantite": 0},
        )

        stock = StockMedicament.objects.select_for_update().get(
            pk=stock.pk
        )

        stock.quantite += quantite
        stock.save(update_fields=["quantite", "date_modification"])

    # Déterminer si la commande est partiellement ou totalement reçue.
    total_commande = commande.lignes.aggregate(
        total=Sum("quantite")
    )["total"] or 0

    total_recu = LigneReception.objects.filter(
        ligne_commande__commande=commande
    ).aggregate(
        total=Sum("quantite_recue")
    )["total"] or 0

    if total_recu >= total_commande:
        commande.statut = Commande.Statut.RECUE
    else:
        commande.statut = Commande.Statut.PARTIELLEMENT_RECUE

    commande.save(update_fields=["statut"])

    # Journaliser l'opération.
    details = (
        f"Réception {reception.numero} de la commande "
        f"{commande.numero}. Quantité totale reçue : "
        f"{sum(quantite for _, quantite in lignes_valides)}."
    )

    JournalAudit.objects.create(
        utilisateur=utilisateur,
        action="RECEPTION_MEDICAMENTS",
        description=details,
        adresse_ip=adresse_ip,
    )

    return reception

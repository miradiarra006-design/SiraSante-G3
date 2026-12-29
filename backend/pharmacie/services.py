from django.db import transaction
from django.db.models import Sum
from django.utils import timezone
from rest_framework.exceptions import ValidationError
from patients.models import Patient, Prescription

from audit.models import JournalAudit

from .models import (
    Commande,
    LigneCommande,
    ReceptionCommande,
    LigneReception,
    StockMedicament,
    LotMedicament,
    LigneLotReception,
    Medicament,
    Delivrance,
    LigneDelivrance,
    LigneLotDelivrance,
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
    US09 / US10 :
    Enregistrer une réception partielle ou totale,
    identifier les lots et actualiser automatiquement le stock.
    """

    # Verrouiller la commande.
    try:
        commande = Commande.objects.select_for_update().get(
            pk=commande_id
        )
    except Commande.DoesNotExist:
        raise ValidationError("Cette commande n'existe pas.")

    # Seules les commandes envoyées ou partiellement reçues
    # peuvent être réceptionnées.
    if commande.statut not in (
        Commande.Statut.ENVOYEE,
        Commande.Statut.PARTIELLEMENT_RECUE,
    ):
        raise ValidationError(
            "Seules les commandes envoyées peuvent être réceptionnées."
        )

    if not lignes_data:
        raise ValidationError(
            "La réception doit contenir au moins un médicament."
        )

    identifiants = [
        ligne["ligne_commande"].pk
        for ligne in lignes_data
    ]

    if len(identifiants) != len(set(identifiants)):
        raise ValidationError(
            "Une ligne de commande ne peut apparaître "
            "qu'une seule fois dans une réception."
        )

    date_du_jour = timezone.localdate()
    lignes_valides = []

    # Valider les lignes et les lots avant toute modification.
    for donnee in lignes_data:

        ligne_id = donnee["ligne_commande"].pk
        lots_data = donnee.get("lots", [])

        if not lots_data:
            raise ValidationError(
                "Chaque ligne doit contenir au moins un lot."
            )

        try:
            ligne_commande = (
                LigneCommande.objects.select_for_update()
                .select_related("medicament")
                .get(
                    pk=ligne_id,
                    commande=commande,
                )
            )
        except LigneCommande.DoesNotExist:
            raise ValidationError(
                "Une ligne de réception ne correspond pas "
                "à cette commande."
            )

        numeros_lots = [
            lot["numero_lot"].strip()
            for lot in lots_data
        ]

        if len(numeros_lots) != len(set(numeros_lots)):
            raise ValidationError(
                "Un même numéro de lot ne peut apparaître "
                "qu'une seule fois sur une même ligne."
            )

        quantite_totale = 0
        lots_valides = []

        for lot_data in lots_data:

            numero_lot = lot_data["numero_lot"].strip()
            date_peremption = lot_data["date_peremption"]
            quantite = lot_data["quantite_recue"]

            if not numero_lot:
                raise ValidationError(
                    "Le numéro de lot est obligatoire."
                )

            if quantite <= 0:
                raise ValidationError(
                    "La quantité reçue doit être supérieure à zéro."
                )

            if date_peremption < date_du_jour:
                raise ValidationError(
                    f"Le lot {numero_lot} est déjà périmé."
                )

            # Vérifier l'existence et la cohérence du lot.
            lot_existant = LotMedicament.objects.filter(
                medicament=ligne_commande.medicament,
                numero_lot=numero_lot,
            ).first()

            if lot_existant:
                lot_existant = (
                    LotMedicament.objects.select_for_update()
                    .get(pk=lot_existant.pk)
                )

                if lot_existant.date_peremption != date_peremption:
                    raise ValidationError(
                        f"Le lot {numero_lot} existe déjà "
                        "avec une autre date de péremption."
                    )

            lots_valides.append({
                "numero_lot": numero_lot,
                "date_peremption": date_peremption,
                "quantite_recue": quantite,
            })

            quantite_totale += quantite

        # Vérifier la quantité restant à réceptionner.
        deja_recue = (
            LigneReception.objects.filter(
                ligne_commande=ligne_commande
            ).aggregate(
                total=Sum("quantite_recue")
            )["total"] or 0
        )

        reste_a_recevoir = ligne_commande.quantite - deja_recue

        if quantite_totale > reste_a_recevoir:
            raise ValidationError(
                f"Quantité excessive pour "
                f"{ligne_commande.medicament.nom}. "
                f"Reste à recevoir : {reste_a_recevoir}."
            )

        lignes_valides.append({
            "ligne_commande": ligne_commande,
            "quantite_totale": quantite_totale,
            "lots": lots_valides,
        })

    # Créer la réception.
    reception = ReceptionCommande.objects.create(
        commande=commande,
        receptionnee_par=utilisateur,
        observation=observation,
    )

    quantite_generale_recue = 0

    # Enregistrer les lignes, les lots et le stock.
    for ligne_data in lignes_valides:

        ligne_commande = ligne_data["ligne_commande"]
        quantite_totale = ligne_data["quantite_totale"]
        medicament = ligne_commande.medicament

        # Verrouiller le médicament pour éviter les créations
        # concurrentes d'un même numéro de lot.
        Medicament.objects.select_for_update().get(
            pk=medicament.pk
        )

        ligne_reception = LigneReception.objects.create(
            reception=reception,
            ligne_commande=ligne_commande,
            quantite_recue=quantite_totale,
        )

        for lot_data in ligne_data["lots"]:

            lot, _ = LotMedicament.objects.get_or_create(
                medicament=medicament,
                numero_lot=lot_data["numero_lot"],
                defaults={
                    "date_peremption": lot_data["date_peremption"],
                    "quantite_initiale": 0,
                    "quantite_restante": 0,
                },
            )

            lot = LotMedicament.objects.select_for_update().get(
                pk=lot.pk
            )

            if lot.date_peremption != lot_data["date_peremption"]:
                raise ValidationError(
                    f"Le lot {lot.numero_lot} possède une date "
                    "de péremption différente de celle enregistrée."
                )

            quantite = lot_data["quantite_recue"]

            lot.quantite_initiale += quantite
            lot.quantite_restante += quantite

            lot.save(update_fields=[
                "quantite_initiale",
                "quantite_restante",
            ])

            LigneLotReception.objects.create(
                ligne_reception=ligne_reception,
                lot=lot,
                quantite_recue=quantite,
            )

        # Actualiser le stock global.
        stock, _ = StockMedicament.objects.get_or_create(
            medicament=medicament,
            defaults={"quantite": 0},
        )

        stock = StockMedicament.objects.select_for_update().get(
            pk=stock.pk
        )

        stock.quantite += quantite_totale

        stock.save(update_fields=[
            "quantite",
            "date_modification",
        ])

        quantite_generale_recue += quantite_totale

    # Actualiser le statut de la commande.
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
        f"{quantite_generale_recue}."
    )

    JournalAudit.objects.create(
        utilisateur=utilisateur,
        action="RECEPTION_MEDICAMENTS",
        description=details,
        adresse_ip=adresse_ip,
    )

    return reception


@transaction.atomic
def prelever_stock_fefo(medicament_id, quantite):
    """
    US10 :
    Prélever une quantité de médicament selon la règle FEFO
    (First Expired, First Out).

    Les lots dont la date de péremption est aujourd'hui
    restent utilisables.

    Retourne la liste des lots utilisés pour le prélèvement.
    """

    if not isinstance(quantite, int) or isinstance(quantite, bool):
        raise ValidationError(
            "La quantité demandée doit être un nombre entier."
        )

    if quantite <= 0:
        raise ValidationError(
            "La quantité à prélever doit être supérieure à zéro."
        )

    # Verrouiller le médicament.
    try:
        medicament = Medicament.objects.select_for_update().get(
            pk=medicament_id
        )
    except Medicament.DoesNotExist:
        raise ValidationError(
            "Ce médicament n'existe pas."
        )

    date_du_jour = timezone.localdate()

    # Sélectionner les lots utilisables selon FEFO.
    lots = list(
        LotMedicament.objects.select_for_update()
        .filter(
            medicament=medicament,
            quantite_restante__gt=0,
            date_peremption__gte=date_du_jour,
        )
        .order_by("date_peremption", "id")
    )

    quantite_disponible = sum(
        lot.quantite_restante
        for lot in lots
    )

    if quantite_disponible < quantite:
        raise ValidationError(
            f"Stock utilisable insuffisant pour {medicament.nom}. "
            f"Quantité demandée : {quantite}. "
            f"Quantité disponible : {quantite_disponible}."
        )

    # Verrouiller le stock global.
    try:
        stock = StockMedicament.objects.select_for_update().get(
            medicament=medicament
        )
    except StockMedicament.DoesNotExist:
        raise ValidationError(
            "Aucun stock global n'est enregistré pour ce médicament."
        )

    if stock.quantite < quantite:
        raise ValidationError(
            "Le stock global est incohérent avec les lots disponibles."
        )

    quantite_restante_a_prelever = quantite
    lots_preleves = []

    # Prélever les lots dans l'ordre de péremption.
    for lot in lots:

        if quantite_restante_a_prelever == 0:
            break

        quantite_prelevee = min(
            lot.quantite_restante,
            quantite_restante_a_prelever,
        )

        lot.quantite_restante -= quantite_prelevee

        lot.save(update_fields=[
            "quantite_restante",
        ])

        lots_preleves.append({
            "lot_id": lot.pk,
            "numero_lot": lot.numero_lot,
            "date_peremption": lot.date_peremption,
            "quantite_prelevee": quantite_prelevee,
        })

        quantite_restante_a_prelever -= quantite_prelevee

    # Actualiser le stock global.
    stock.quantite -= quantite

    stock.save(update_fields=[
        "quantite",
        "date_modification",
    ])

    return lots_preleves


@transaction.atomic
def enregistrer_delivrance(
    patient_id,
    lignes_data,
    utilisateur,
    prescription_id=None,
    observation="",
    adresse_ip=None,
):
    """
    US11 : enregistrer une délivrance de médicaments,
    prélever automatiquement le stock selon FEFO
    et conserver la traçabilité des lots.
    """

    # Vérifier le patient.
    try:
        patient = Patient.objects.select_for_update().get(
            pk=patient_id
        )
    except Patient.DoesNotExist:
        raise ValidationError("Ce patient n'existe pas.")

    # Vérifier la prescription si elle est fournie.
    prescription = None

    if prescription_id is not None:
        try:
            prescription = (
                Prescription.objects.select_related(
                    "consultation__visite__patient"
                ).get(pk=prescription_id)
            )
        except Prescription.DoesNotExist:
            raise ValidationError("Cette prescription n'existe pas.")

        if prescription.consultation.visite.patient_id != patient.pk:
            raise ValidationError(
                "Cette prescription ne correspond pas au patient sélectionné."
            )

    # Vérifier les lignes de délivrance.
    if not lignes_data:
        raise ValidationError(
            "La délivrance doit contenir au moins un médicament."
        )

    identifiants = [
        ligne["medicament"].pk
        for ligne in lignes_data
    ]

    if len(identifiants) != len(set(identifiants)):
        raise ValidationError(
            "Un médicament ne peut apparaître qu'une seule fois."
        )

    lignes_valides = []

    for donnee in lignes_data:
        medicament = donnee["medicament"]
        quantite = donnee["quantite"]

        if not isinstance(quantite, int) or isinstance(quantite, bool):
            raise ValidationError(
                "La quantité doit être un nombre entier."
            )

        if quantite <= 0:
            raise ValidationError(
                "La quantité doit être supérieure à zéro."
            )

        try:
            medicament = Medicament.objects.get(
                pk=medicament.pk,
                actif=True,
            )
        except Medicament.DoesNotExist:
            raise ValidationError(
                "Un médicament sélectionné n'existe pas ou est inactif."
            )

        lignes_valides.append({
            "medicament": medicament,
            "quantite": quantite,
        })

    # Créer la délivrance.
    delivrance = Delivrance.objects.create(
        patient=patient,
        prescription=prescription,
        delivre_par=utilisateur,
        observation=observation,
    )

    details_medicaments = []

    # Enregistrer les lignes et prélever les lots selon FEFO.
    for ligne_data in lignes_valides:
        medicament = ligne_data["medicament"]
        quantite = ligne_data["quantite"]

        ligne_delivrance = LigneDelivrance.objects.create(
            delivrance=delivrance,
            medicament=medicament,
            quantite=quantite,
        )

        lots_preleves = prelever_stock_fefo(
            medicament_id=medicament.pk,
            quantite=quantite,
        )

        for lot_data in lots_preleves:
            lot = LotMedicament.objects.get(
                pk=lot_data["lot_id"]
            )

            LigneLotDelivrance.objects.create(
                ligne_delivrance=ligne_delivrance,
                lot=lot,
                quantite_prelevee=lot_data["quantite_prelevee"],
            )

        details_medicaments.append(
            f"{medicament.nom} : {quantite}"
        )

    # Journaliser la délivrance.
    details = (
        f"Délivrance {delivrance.numero} au patient "
        f"{patient.numero_dossier}. Médicaments : "
        f"{', '.join(details_medicaments)}."
    )

    if prescription:
        details += f" Prescription associée : {prescription.pk}."

    JournalAudit.objects.create(
        utilisateur=utilisateur,
        action="DELIVRANCE_MEDICAMENTS",
        description=details,
        adresse_ip=adresse_ip,
    )

    return delivrance

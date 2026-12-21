from django.db import transaction
from django.utils import timezone

from patients.models import Consultation, Visite
from .models import SuiviConsultation

EN_COURS = "EN_COURS"
VALIDEE = "VALIDEE"
VISITE_TERMINEE = "TERMINEE"


def _suivi(consultation):
    try:
        return consultation.suivi
    except SuiviConsultation.DoesNotExist:
        return None


@transaction.atomic
def creer_consultation(data, utilisateur, hors_ligne=False):
    """US06 : crée la visite (date réelle de passage) et sa consultation."""
    ticket = data.get("ticket")
    maintenant = timezone.now()
    visite = Visite.objects.create(
        patient=data["patient"],
        utilisateur=utilisateur,
        date_reelle=data.get("date_reelle") or maintenant,
        service=data.get("service") or "Consultation",
        urgence=bool(ticket and ticket.urgence),
        statut=EN_COURS,
    )
    consultation = Consultation.objects.create(
        visite=visite,
        utilisateur=utilisateur,
        constantes=data.get("constantes", ""),
        motif=data["motif"],
        diagnostic=data.get("diagnostic", ""),
        statut=EN_COURS,
    )
    extra = {"uuid": data["uuid"]} if data.get("uuid") else {}
    SuiviConsultation.objects.create(
        consultation=consultation,
        date_prevue=data.get("date_prevue"),
        ticket=ticket,
        modifie_le=data.get("modifie_le") or maintenant,
        hors_ligne=hors_ligne,
        synchronise_le=maintenant if hors_ligne else None,
        **extra,
    )
    return consultation


@transaction.atomic
def mettre_a_jour(consultation, data):
    visite = consultation.visite
    if "date_reelle" in data:
        visite.date_reelle = data["date_reelle"]
        visite.save(update_fields=["date_reelle"])
    for champ in ("motif", "constantes", "diagnostic"):
        if champ in data:
            setattr(consultation, champ, data[champ])
    consultation.save()
    suivi = _suivi(consultation)
    if suivi:
        if "date_prevue" in data:
            suivi.date_prevue = data["date_prevue"]
        if data.get("ticket"):
            suivi.ticket = data["ticket"]
        suivi.modifie_le = data.get("modifie_le") or timezone.now()
        suivi.synchronise_le = timezone.now() if data.get("modifie_le") else suivi.synchronise_le
        suivi.save()
    return consultation


@transaction.atomic
def valider(consultation):
    """RG10 : une consultation validée ne se modifie plus."""
    maintenant = timezone.now()
    consultation.statut = VALIDEE
    consultation.date_validation = maintenant
    consultation.save(update_fields=["statut", "date_validation"])
    consultation.visite.statut = VISITE_TERMINEE
    consultation.visite.save(update_fields=["statut"])
    suivi = _suivi(consultation)
    if suivi:
        suivi.modifie_le = maintenant
        suivi.save(update_fields=["modifie_le"])
    return consultation


def representer(consultation):
    visite = consultation.visite
    suivi = _suivi(consultation)
    date_prevue = suivi.date_prevue if suivi else None
    ecart = None
    if date_prevue:
        ecart = (timezone.localtime(visite.date_reelle).date() - date_prevue).days
    return {
        "id": consultation.pk,
        "uuid": str(suivi.uuid) if suivi else None,
        "patient": visite.patient_id,
        "patient_nom": f"{visite.patient.prenom} {visite.patient.nom}",
        "ticket_numero": suivi.ticket.numero if suivi and suivi.ticket else None,
        "date_prevue": date_prevue,
        "date_reelle": visite.date_reelle,
        "ecart_jours": ecart,
        "service": visite.service,
        "motif": consultation.motif,
        "constantes": consultation.constantes,
        "diagnostic": consultation.diagnostic,
        "statut": consultation.statut,
        "modifie_le": suivi.modifie_le if suivi else None,
        "hors_ligne": suivi.hors_ligne if suivi else False,
    }

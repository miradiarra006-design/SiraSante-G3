from django.utils import timezone

SEUIL_ENFANT = 5  # RG04 : enfant de moins de 5 ans

TARIFS_PAR_DEFAUT = [
    ("CONSULTATION_ADULTE", "Consultation adulte", 1000),
    ("CONSULTATION_ENFANT", "Consultation enfant de moins de 5 ans", 500),
    ("CPN", "Consultation prénatale", 500),
    ("VACCINATION", "Vaccination", 0),
]


def age_en_annees(patient):
    """Âge du patient : calculé depuis la date de naissance, sinon l'âge saisi à l'accueil."""
    naissance = patient.date_naissance
    if naissance:
        today = timezone.localdate()
        return today.year - naissance.year - ((today.month, today.day) < (naissance.month, naissance.day))
    return patient.age


def categorie_pour(service, age):
    if service == "CPN":
        return "CPN"
    if service == "VACCINATION":
        return "VACCINATION"
    return "CONSULTATION_ENFANT" if age is not None and age < SEUIL_ENFANT else "CONSULTATION_ADULTE"

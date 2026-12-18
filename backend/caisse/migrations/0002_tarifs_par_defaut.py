from django.db import migrations

TARIFS = [
    ("CONSULTATION_ADULTE", "Consultation adulte", 1000),
    ("CONSULTATION_ENFANT", "Consultation enfant de moins de 5 ans", 500),
    ("CPN", "Consultation prénatale", 500),
    ("VACCINATION", "Vaccination", 0),
]


def creer_tarifs(apps, schema_editor):
    Tarif = apps.get_model("caisse", "Tarif")
    for categorie, libelle, montant in TARIFS:
        Tarif.objects.get_or_create(categorie=categorie, defaults={"libelle": libelle, "montant": montant})


class Migration(migrations.Migration):
    dependencies = [("caisse", "0001_initial")]
    operations = [migrations.RunPython(creer_tarifs, migrations.RunPython.noop)]

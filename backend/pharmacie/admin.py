from django.contrib import admin
from .models import Medicament, Fournisseur, Commande, LigneCommande


@admin.register(Medicament)
class MedicamentAdmin(admin.ModelAdmin):
    list_display = (
        "code",
        "nom",
        "dosage",
        "forme",
        "unite",
        "actif",
    )
    list_filter = ("forme", "actif")
    search_fields = ("code", "nom", "dosage")
    ordering = ("nom",)


@admin.register(Fournisseur)
class FournisseurAdmin(admin.ModelAdmin):
    list_display = (
        "nom",
        "telephone",
        "email",
        "personne_contact",
        "actif",
    )
    list_filter = ("actif",)
    search_fields = ("nom", "telephone", "email")
    ordering = ("nom",)


class LigneCommandeInline(admin.TabularInline):
    model = LigneCommande
    extra = 1


@admin.register(Commande)
class CommandeAdmin(admin.ModelAdmin):
    list_display = (
        "numero",
        "fournisseur",
        "date_commande",
        "statut",
        "cree_par",
    )
    list_filter = ("statut", "date_commande")
    search_fields = ("numero", "fournisseur__nom")
    ordering = ("-date_creation",)
    inlines = [LigneCommandeInline]


@admin.register(LigneCommande)
class LigneCommandeAdmin(admin.ModelAdmin):
    list_display = (
        "commande",
        "medicament",
        "quantite",
        "prix_unitaire",
    )
    search_fields = (
        "commande__numero",
        "medicament__nom",
    )
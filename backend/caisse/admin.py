from django.contrib import admin
from .models import Tarif, Ticket, Paiement

admin.site.register([Tarif, Ticket, Paiement])
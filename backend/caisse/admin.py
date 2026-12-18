from django.contrib import admin

from .models import Tarif, Ticket

admin.site.register([Tarif, Ticket])

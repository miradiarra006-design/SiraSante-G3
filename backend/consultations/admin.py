from django.contrib import admin

from .models import ConflitSync, SuiviConsultation

admin.site.register([SuiviConsultation, ConflitSync])

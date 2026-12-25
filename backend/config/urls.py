"""
URL configuration for config project.
"""

from django.contrib import admin
from django.urls import path, include

urlpatterns = [
    path('admin/', admin.site.urls),

    # API utilisateurs et patients
    path('api/', include('utilisateurs.urls')),
    path('api/', include('patients.urls')),

    # API consultations
    path('api/', include('consultations.urls')),

    # API caisse et assurances
    path('api/', include('caisse.urls')),
    path('api/', include('assurances.urls')),
    path('api/', include('pharmacie.urls')),
]
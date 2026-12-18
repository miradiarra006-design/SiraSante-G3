from rest_framework import serializers

from .models import AssurancePatient


class AssuranceSerializer(serializers.ModelSerializer):
    class Meta:
        model = AssurancePatient
        fields = ["id", "patient", "organisme", "numero_assure", "date_validite",
                  "statut", "verifie_par", "date_verification"]
        read_only_fields = ["id", "patient", "statut", "verifie_par", "date_verification"]

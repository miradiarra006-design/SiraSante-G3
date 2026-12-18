from rest_framework import serializers
from .models import Consultation


class ConsultationSerializer(serializers.ModelSerializer):
    class Meta:
        model = Consultation
        fields = [
            "id",
            "patient_id",
            "medecin",
            "motif",
            "observations",
            "statut",
            "created_at",
            "updated_at",
        ]
        read_only_fields = ["id", "medecin", "created_at", "updated_at"]

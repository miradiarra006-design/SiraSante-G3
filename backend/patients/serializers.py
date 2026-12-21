from rest_framework import serializers
from .models import (
    Patient,
    Visite,
    Consultation,
    Prescription,
    LignePrescription,
)


# ==========================================
# SERIALIZER PATIENT — US04
# ==========================================

class PatientSerializer(serializers.ModelSerializer):
    date_derniere_consultation = serializers.SerializerMethodField()

    class Meta:
        model = Patient
        fields = [
            'id',
            'numero_dossier',
            'nom',
            'prenom',
            'date_naissance',
            'age',
            'sexe',
            'telephone',
            'quartier',
            'autre_contact',
            'date_creation',
            'date_derniere_consultation',
        ]

        read_only_fields = [
            'id',
            'numero_dossier',
            'date_creation',
        ]

    def get_date_derniere_consultation(self, obj):
        if hasattr(obj, 'date_derniere_consultation'):
            return obj.date_derniere_consultation

        return obj.visites.filter(
            consultation__isnull=False
        ).order_by(
            '-date_reelle'
        ).values_list(
            'date_reelle',
            flat=True,
        ).first()

    def validate(self, data):
        # Récupérer les valeurs existantes lors d'une modification.
        valeurs = {}

        if self.instance:
            valeurs = {
                'nom': self.instance.nom,
                'date_naissance': self.instance.date_naissance,
                'age': self.instance.age,
                'telephone': self.instance.telephone,
            }

        valeurs.update(data)

        date_naissance = valeurs.get('date_naissance')
        age = valeurs.get('age')

        # RG : date de naissance ou âge obligatoire.
        if not date_naissance and age is None:
            raise serializers.ValidationError(
                "Veuillez renseigner la date de naissance ou l'âge du patient."
            )

        # Vérification des doublons.
        doublons = Patient.objects.filter(
            nom__iexact=valeurs.get('nom', ''),
            date_naissance=date_naissance,
            telephone=valeurs.get('telephone', '')
        )

        # Ne pas considérer le patient actuel comme un doublon.
        if self.instance:
            doublons = doublons.exclude(pk=self.instance.pk)

        if doublons.exists():
            raise serializers.ValidationError(
                "Ce patient existe déjà dans le système."
            )

        return data


# ==========================================
# SERIALIZER LIGNE DE PRESCRIPTION — US02
# ==========================================

class LignePrescriptionSerializer(serializers.ModelSerializer):

    class Meta:
        model = LignePrescription
        fields = [
            'id',
            'quantite_prescrite',
            'posologie',
        ]


# ==========================================
# SERIALIZER PRESCRIPTION — US02
# ==========================================

class PrescriptionSerializer(serializers.ModelSerializer):

    lignes = LignePrescriptionSerializer(
        many=True,
        read_only=True
    )

    class Meta:
        model = Prescription
        fields = [
            'id',
            'date',
            'lignes',
        ]


# ==========================================
# SERIALIZER CONSULTATION — US02
# ==========================================

class ConsultationSerializer(serializers.ModelSerializer):

    prescriptions = PrescriptionSerializer(
        many=True,
        read_only=True
    )

    class Meta:
        model = Consultation
        fields = [
            'id',
            'constantes',
            'motif',
            'diagnostic',
            'statut',
            'date_validation',
            'prescriptions',
        ]


# ==========================================
# SERIALIZER VISITE — US02
# ==========================================

class VisiteSerializer(serializers.ModelSerializer):

    consultation = serializers.SerializerMethodField()

    class Meta:
        model = Visite
        fields = [
            'id',
            'date_reelle',
            'service',
            'urgence',
            'statut',
            'consultation',
        ]

    def get_consultation(self, obj):
        try:
            return ConsultationSerializer(obj.consultation).data
        except Consultation.DoesNotExist:
            return None


# ==========================================
# SERIALIZER DOSSIER MEDICAL — US02
# ==========================================

class DossierMedicalSerializer(serializers.ModelSerializer):

    visites = VisiteSerializer(
        many=True,
        read_only=True
    )

    class Meta:
        model = Patient
        fields = [
            'id',
            'numero_dossier',
            'nom',
            'prenom',
            'date_naissance',
            'age',
            'sexe',
            'visites',
        ]
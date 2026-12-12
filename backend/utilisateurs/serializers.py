from rest_framework import serializers
from django.contrib.auth.models import User, Group
from .models import ProfilUtilisateur


class UtilisateurSerializer(serializers.ModelSerializer):

    username = serializers.CharField(
        required=True,
        allow_blank=False,
        error_messages={
            'required': "L'identifiant est obligatoire.",
            'blank': "Veuillez saisir un identifiant.",
        }
    )

    role = serializers.CharField(write_only=True, required=True)
    telephone = serializers.CharField(
        write_only=True,
        required=False,
        allow_blank=True
    )

    class Meta:
        model = User
        fields = [
            'id',
            'username',
            'first_name',
            'last_name',
            'password',
            'role',
            'telephone',
            'is_active',
        ]
        extra_kwargs = {
            'password': {'write_only': True}
        }

    def create(self, validated_data):
        role_nom = validated_data.pop('role')
        telephone = validated_data.pop('telephone', '')

        try:
            groupe = Group.objects.get(name=role_nom)
        except Group.DoesNotExist:
            raise serializers.ValidationError({
                'role': "Ce rôle n'existe pas."
            })

        utilisateur = User.objects.create_user(**validated_data)
        utilisateur.groups.add(groupe)

        ProfilUtilisateur.objects.create(
            utilisateur=utilisateur,
            telephone=telephone
        )

        return utilisateur

    def update(self, instance, validated_data):
        role_nom = validated_data.pop('role', None)
        telephone = validated_data.pop('telephone', None)
        password = validated_data.pop('password', None)

        for attribut, valeur in validated_data.items():
            setattr(instance, attribut, valeur)

        if password:
            instance.set_password(password)

        instance.save()

        profil, _ = ProfilUtilisateur.objects.get_or_create(
            utilisateur=instance
        )

        if telephone is not None:
            profil.telephone = telephone
            profil.save()

        if role_nom is not None:
            try:
                groupe = Group.objects.get(name=role_nom)
            except Group.DoesNotExist:
                raise serializers.ValidationError({
                    'role': "Ce rôle n'existe pas."
                })

            instance.groups.clear()
            instance.groups.add(groupe)

        return instance

    def to_representation(self, instance):
        data = super().to_representation(instance)

        groupe = instance.groups.first()
        data['role'] = groupe.name if groupe else None

        try:
            data['telephone'] = instance.profil_utilisateur.telephone
        except ProfilUtilisateur.DoesNotExist:
            data['telephone'] = ''

        return data
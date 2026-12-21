from audit.models import JournalAudit


def journaliser(request, action, description):
    """Traçabilité : toute opération de caisse est datée et attribuée à un utilisateur."""
    JournalAudit.objects.create(
        utilisateur=request.user,
        action=action,
        description=description,
        adresse_ip=request.META.get("REMOTE_ADDR"),
    )

from django import forms

from accounts.models import User

from .models import MaintenanceRequest


class AssignmentForm(forms.Form):
    technician = forms.ModelChoiceField(
        queryset=User.objects.filter(role=User.Role.TECHNICIAN, is_active=True),
        widget=forms.Select(attrs={'class': 'form-select'}),
    )
    notes = forms.CharField(
        required=False,
        widget=forms.Textarea(attrs={'class': 'form-control', 'rows': 2}),
    )


class StatusForm(forms.Form):
    status = forms.ChoiceField(widget=forms.Select(attrs={'class': 'form-select'}))
    notes = forms.CharField(
        required=False,
        widget=forms.Textarea(attrs={'class': 'form-control', 'rows': 2}),
    )

    def __init__(self, *args, allowed, **kwargs):
        super().__init__(*args, **kwargs)
        self.fields['status'].choices = [
            choice for choice in MaintenanceRequest.Status.choices if choice[0] in allowed
        ]

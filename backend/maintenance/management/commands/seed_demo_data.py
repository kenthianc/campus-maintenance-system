import os
import random
from datetime import timedelta

from django.conf import settings
from django.core.management.base import BaseCommand, CommandError
from django.db import transaction
from django.utils import timezone

from accounts.models import User
from facilities.models import Building, Facility, ServiceCategory
from maintenance.models import Assignment, MaintenanceRequest, StatusHistory
from notifications.models import Notification


BUILDINGS = [
    ("ADM", "Administration Building", "University Avenue"),
    ("COE", "College of Engineering", "East Academic Quadrangle"),
    ("COS", "College of Science", "North Academic Quadrangle"),
    ("LIB", "Main Library", "Central Campus Walk"),
    ("STC", "Student Center", "Central Campus Walk"),
    ("GYM", "University Gymnasium", "West Sports Complex"),
    ("HSC", "Health Services Center", "South Campus Road"),
    ("ITC", "Information Technology Center", "East Campus Road"),
]

FACILITIES = {
    "ADM": [
        ("LOBBY", "Main Lobby", "Ground Floor"),
        ("REG", "Registrar's Office", "Ground Floor"),
        ("FIN", "Finance Office", "Second Floor"),
        ("HR", "Human Resources Office", "Second Floor"),
        ("CONF", "Conference Room", "Third Floor"),
    ],
    "COE": [
        ("101", "Lecture Room 101", "Ground Floor"),
        ("201", "Electronics Laboratory", "Second Floor"),
        ("202", "Computer Engineering Laboratory", "Second Floor"),
        ("301", "Mechanical Workshop", "Third Floor"),
        ("FAC", "Engineering Faculty Room", "Third Floor"),
    ],
    "COS": [
        ("105", "Chemistry Laboratory", "Ground Floor"),
        ("108", "Biology Laboratory", "Ground Floor"),
        ("205", "Physics Laboratory", "Second Floor"),
        ("210", "Science Lecture Hall", "Second Floor"),
        ("FAC", "Science Faculty Room", "Third Floor"),
    ],
    "LIB": [
        ("CIRC", "Circulation Area", "Ground Floor"),
        ("READ1", "General Reading Area", "Second Floor"),
        ("READ2", "Graduate Reading Area", "Third Floor"),
        ("ARCH", "Archives Room", "Third Floor"),
        ("COMP", "Computer Area", "Second Floor"),
    ],
    "STC": [
        ("FOOD", "Food Court", "Ground Floor"),
        ("ORG", "Student Organization Hub", "Second Floor"),
        ("AUD", "Multipurpose Auditorium", "Third Floor"),
        ("LOUNGE", "Student Lounge", "Second Floor"),
        ("REST", "Public Restrooms", "Ground Floor"),
    ],
    "GYM": [
        ("COURT", "Main Basketball Court", "Ground Floor"),
        ("FIT", "Fitness Room", "Second Floor"),
        ("LOCK-M", "Men's Locker Room", "Ground Floor"),
        ("LOCK-F", "Women's Locker Room", "Ground Floor"),
        ("BLEACH", "Bleacher Area", "Second Floor"),
    ],
    "HSC": [
        ("RECEP", "Reception Area", "Ground Floor"),
        ("CONS1", "Consultation Room 1", "Ground Floor"),
        ("CONS2", "Consultation Room 2", "Ground Floor"),
        ("DENT", "Dental Clinic", "Second Floor"),
        ("PHARM", "Campus Pharmacy", "Ground Floor"),
    ],
    "ITC": [
        ("NOC", "Network Operations Center", "Ground Floor"),
        ("LAB1", "Computer Laboratory 1", "Second Floor"),
        ("LAB2", "Computer Laboratory 2", "Second Floor"),
        ("SERVER", "Server Room", "Ground Floor"),
        ("HELP", "IT Help Desk", "Ground Floor"),
    ],
}

CATEGORIES = [
    ("Electrical", "Lighting, outlets, circuit breakers, and electrical fixtures."),
    ("Plumbing", "Water supply, drainage, leaks, and plumbing fixtures."),
    ("Air Conditioning", "Cooling, ventilation, and air-conditioning equipment."),
    ("Carpentry", "Doors, windows, cabinets, furniture, and wooden fixtures."),
    ("Cleaning and Sanitation", "Cleaning, waste handling, and sanitation concerns."),
    ("Network and Internet", "Campus network, Wi-Fi, and structured cabling concerns."),
    ("Computer Equipment", "Desktop computers, peripherals, and laboratory equipment."),
    ("Safety and Security", "Locks, alarms, emergency fixtures, and safety hazards."),
    ("Grounds and Landscaping", "Outdoor walkways, vegetation, drainage, and campus grounds."),
    ("General Repair", "Building and equipment concerns outside specialized categories."),
]

ADMINISTRATORS = [
    ("admin.campuscare", "Elena", "Villanueva", "ADM-0001", True),
    ("maria.santos", "Maria", "Santos", "ADM-0002", False),
    ("roberto.lim", "Roberto", "Lim", "ADM-0003", False),
]

TECHNICIANS = [
    ("tech.angelo.reyes", "Angelo", "Reyes", "TEC-1001", "Electrical"),
    ("tech.jose.cruz", "Jose", "Cruz", "TEC-1002", "Plumbing"),
    ("tech.carlo.mendoza", "Carlo", "Mendoza", "TEC-1003", "Air Conditioning"),
    ("tech.ryan.garcia", "Ryan", "Garcia", "TEC-1004", "Carpentry"),
    ("tech.liza.ramos", "Liza", "Ramos", "TEC-1005", "Cleaning and Sanitation"),
    ("tech.paolo.navarro", "Paolo", "Navarro", "TEC-1006", "Network and Internet"),
    ("tech.michelle.tan", "Michelle", "Tan", "TEC-1007", "Computer Equipment"),
    ("tech.daniel.flores", "Daniel", "Flores", "TEC-1008", "Safety and Security"),
    ("tech.ana.bautista", "Ana", "Bautista", "TEC-1009", "Grounds and Landscaping"),
    ("tech.mark.dela-cruz", "Mark", "Dela Cruz", "TEC-1010", "General Repair"),
]

REQUESTERS = [
    ("juan.delos-santos", "Juan", "Delos Santos", "STU-2024-001", "College of Engineering"),
    ("bea.martinez", "Bea", "Martinez", "STU-2024-002", "College of Engineering"),
    ("nathan.aquino", "Nathan", "Aquino", "STU-2024-003", "College of Science"),
    ("kim.valdez", "Kim", "Valdez", "STU-2024-004", "College of Science"),
    ("gabriel.torres", "Gabriel", "Torres", "STU-2024-005", "College of Business"),
    ("sofia.castillo", "Sofia", "Castillo", "STU-2024-006", "College of Arts and Sciences"),
    ("miguel.fernandez", "Miguel", "Fernandez", "STU-2024-007", "College of Engineering"),
    ("claire.ocampo", "Claire", "Ocampo", "STU-2024-008", "College of Education"),
    ("luis.pascual", "Luis", "Pascual", "STU-2024-009", "College of Science"),
    ("trisha.domingo", "Trisha", "Domingo", "STU-2024-010", "College of Nursing"),
    ("marco.salazar", "Marco", "Salazar", "STU-2024-011", "College of Engineering"),
    ("julia.manalo", "Julia", "Manalo", "STU-2024-012", "College of Arts and Sciences"),
    ("adrian.rosales", "Adrian", "Rosales", "STU-2024-013", "College of Business"),
    ("nicole.espino", "Nicole", "Espino", "STU-2024-014", "College of Education"),
    ("vince.soriano", "Vince", "Soriano", "STU-2024-015", "College of Science"),
    ("ella.mercado", "Ella", "Mercado", "STU-2024-016", "College of Nursing"),
    ("faculty.alma.lopez", "Alma", "Lopez", "FAC-2001", "College of Engineering"),
    ("faculty.noel.rivera", "Noel", "Rivera", "FAC-2002", "College of Science"),
    ("faculty.grace.chua", "Grace", "Chua", "FAC-2003", "College of Business"),
    ("faculty.peter.sy", "Peter", "Sy", "FAC-2004", "College of Education"),
    ("staff.jenny.co", "Jenny", "Co", "STF-3001", "Main Library"),
    ("staff.rommel.uy", "Rommel", "Uy", "STF-3002", "Student Affairs"),
    ("staff.teresa.go", "Teresa", "Go", "STF-3003", "Health Services"),
    ("staff.arnold.yap", "Arnold", "Yap", "STF-3004", "Information Technology Center"),
]

ISSUE_TEMPLATES = [
    ("Electrical", "Flickering ceiling lights", "Several ceiling lights flicker continuously and affect room use."),
    ("Electrical", "Power outlet has no electricity", "The wall outlet does not supply power to connected equipment."),
    ("Electrical", "Exposed electrical wiring", "A section of wiring is exposed and requires urgent safety inspection."),
    ("Plumbing", "Leaking faucet", "The faucet continues to drip after being fully closed."),
    ("Plumbing", "Clogged floor drain", "Water drains slowly and begins pooling during regular use."),
    ("Plumbing", "Low water pressure", "Water pressure is too low for normal operation of the fixture."),
    ("Air Conditioning", "Air conditioner is not cooling", "The unit runs but the room temperature does not decrease."),
    ("Air Conditioning", "Air-conditioning unit is leaking", "Condensation is dripping from the indoor unit onto the floor."),
    ("Carpentry", "Door lock is difficult to operate", "The door lock sticks and requires excessive force to open."),
    ("Carpentry", "Broken classroom chair", "A chair has a loose frame and is unsafe for students."),
    ("Cleaning and Sanitation", "Waste bins require collection", "Several waste bins are full and need collection and cleaning."),
    ("Cleaning and Sanitation", "Restroom requires deep cleaning", "The restroom requires sanitation beyond the regular cleaning schedule."),
    ("Network and Internet", "Weak Wi-Fi signal", "The campus Wi-Fi signal frequently drops in this area."),
    ("Network and Internet", "Network port is inactive", "The installed Ethernet port does not provide a network connection."),
    ("Computer Equipment", "Laboratory computer will not start", "The desktop computer does not power on after standard checks."),
    ("Computer Equipment", "Projector display is distorted", "The projector image has incorrect colors and intermittent lines."),
    ("Safety and Security", "Emergency light is not working", "The emergency light does not illuminate during its test cycle."),
    ("Safety and Security", "Window lock is damaged", "The window cannot be secured because its lock is broken."),
    ("Grounds and Landscaping", "Walkway is obstructed by branches", "Overgrown branches reduce the usable width of the walkway."),
    ("Grounds and Landscaping", "Outdoor drain has standing water", "Standing water remains near the drain after rainfall."),
    ("General Repair", "Ceiling panel is damaged", "A ceiling panel is cracked and beginning to sag."),
    ("General Repair", "Loose handrail", "The handrail moves when used and needs to be secured."),
    ("General Repair", "Wall paint is peeling", "A large section of wall paint is peeling and exposing the surface."),
    ("General Repair", "Window glass is cracked", "The window has a visible crack and requires safe replacement."),
]

STATUS_DISTRIBUTION = (
    [MaintenanceRequest.Status.SUBMITTED] * 8
    + [MaintenanceRequest.Status.UNDER_REVIEW] * 8
    + [MaintenanceRequest.Status.ASSIGNED] * 10
    + [MaintenanceRequest.Status.IN_PROGRESS] * 16
    + [MaintenanceRequest.Status.ON_HOLD] * 6
    + [MaintenanceRequest.Status.RESOLVED] * 12
    + [MaintenanceRequest.Status.CLOSED] * 10
    + [MaintenanceRequest.Status.CANCELLED] * 2
)


class Command(BaseCommand):
    help = "Create deterministic, realistic development data for CampusCare."

    @transaction.atomic
    def handle(self, *args, **options):
        password = os.getenv("CAMPUSCARE_DEMO_PASSWORD")
        if not password:
            raise CommandError("Set the CAMPUSCARE_DEMO_PASSWORD environment variable.")

        administrators = self._create_administrators(password)
        technicians = self._create_technicians(password)
        requesters = self._create_requesters(password)
        buildings = self._create_buildings()
        facilities = self._create_facilities(buildings)
        categories = self._create_categories()
        requests = self._create_requests(
            requesters,
            facilities,
            categories,
            administrators,
            technicians,
        )
        self._create_notifications(requests)

        self.stdout.write(self.style.SUCCESS("CampusCare development data is ready."))
        self.stdout.write(
            "Created or updated "
            f"{User.objects.filter(username__in=self._seed_usernames()).count()} users, "
            f"{len(buildings)} buildings, {len(facilities)} facilities, "
            f"{len(categories)} categories, {len(requests)} requests, "
            f"{Assignment.objects.filter(request__in=requests).count()} assignments, "
            f"{StatusHistory.objects.filter(request__in=requests).count()} status records, and "
            f"{Notification.objects.filter(maintenance_request__in=requests).count()} notifications."
        )

    def _seed_usernames(self):
        return [row[0] for row in ADMINISTRATORS + TECHNICIANS + REQUESTERS]

    def _upsert_user(self, password, username, first_name, last_name, institutional_id, **defaults):
        if getattr(settings, "CAMPUSCARE_REVIEW_DEMO", False):
            public_accounts = getattr(settings, "CAMPUSCARE_PUBLIC_DEMO_ACCOUNTS", {})
            if username in public_accounts.values():
                password = getattr(settings, "CAMPUSCARE_PUBLIC_DEMO_PASSWORD", "") or password
        user, _ = User.objects.update_or_create(
            username=username,
            defaults={
                "first_name": first_name,
                "last_name": last_name,
                "email": f"{username}@campuscare.example",
                "institutional_id": institutional_id,
                "is_active": True,
                **defaults,
            },
        )
        user.set_password(password)
        user.save(update_fields=("password",))
        return user

    def _create_administrators(self, password):
        users = []
        django_admin_enabled = not getattr(settings, "CAMPUSCARE_REVIEW_DEMO", False)
        for username, first_name, last_name, institutional_id, is_superuser in ADMINISTRATORS:
            users.append(
                self._upsert_user(
                    password,
                    username,
                    first_name,
                    last_name,
                    institutional_id,
                    role=User.Role.MAINTENANCE_ADMINISTRATOR,
                    department="Facilities Management Office",
                    is_staff=django_admin_enabled,
                    is_superuser=django_admin_enabled and is_superuser,
                )
            )
        return users

    def _create_technicians(self, password):
        return [
            self._upsert_user(
                password,
                username,
                first_name,
                last_name,
                institutional_id,
                role=User.Role.TECHNICIAN,
                department=f"Facilities Management - {specialty}",
                is_staff=False,
                is_superuser=False,
            )
            for username, first_name, last_name, institutional_id, specialty in TECHNICIANS
        ]

    def _create_requesters(self, password):
        return [
            self._upsert_user(
                password,
                username,
                first_name,
                last_name,
                institutional_id,
                role=User.Role.REQUESTER,
                department=department,
                is_staff=False,
                is_superuser=False,
            )
            for username, first_name, last_name, institutional_id, department in REQUESTERS
        ]

    def _create_buildings(self):
        result = {}
        for code, name, address in BUILDINGS:
            result[code], _ = Building.objects.update_or_create(
                code=code,
                defaults={"name": name, "address": address, "is_active": True},
            )
        return result

    def _create_facilities(self, buildings):
        result = []
        for building_code, rows in FACILITIES.items():
            for code, name, floor in rows:
                facility, _ = Facility.objects.update_or_create(
                    building=buildings[building_code],
                    code=code,
                    defaults={"name": name, "floor": floor, "is_active": True},
                )
                result.append(facility)
        return result

    def _create_categories(self):
        result = {}
        for name, description in CATEGORIES:
            result[name], _ = ServiceCategory.objects.update_or_create(
                name=name,
                defaults={"description": description, "is_active": True},
            )
        return result

    def _create_requests(self, requesters, facilities, categories, administrators, technicians):
        randomizer = random.Random(20261130)
        now = timezone.now()
        statuses = list(STATUS_DISTRIBUTION)
        randomizer.shuffle(statuses)
        requests = []
        technicians_by_specialty = {
            row[4]: technicians[position]
            for position, row in enumerate(TECHNICIANS)
        }

        for index in range(72):
            category_name, title, description = ISSUE_TEMPLATES[index % len(ISSUE_TEMPLATES)]
            status = statuses[index]
            created_at = now - timedelta(days=(index * 5) % 120, hours=index % 11)
            priority = self._priority_for(index, title)
            requester = requesters[index % len(requesters)]
            facility = facilities[(index * 7) % len(facilities)]
            reference_number = f"SEED-{index + 1:04d}"
            resolved_at = created_at + timedelta(days=3) if status in {
                MaintenanceRequest.Status.RESOLVED,
                MaintenanceRequest.Status.CLOSED,
            } else None
            closed_at = created_at + timedelta(days=5) if status == MaintenanceRequest.Status.CLOSED else None

            request, _ = MaintenanceRequest.objects.update_or_create(
                reference_number=reference_number,
                defaults={
                    "requester": requester,
                    "facility": facility,
                    "category": categories[category_name],
                    "title": title,
                    "description": description,
                    "priority": priority,
                    "status": status,
                    "preferred_schedule": created_at + timedelta(days=2),
                    "resolved_at": resolved_at,
                    "closed_at": closed_at,
                },
            )
            MaintenanceRequest.objects.filter(pk=request.pk).update(
                created_at=created_at,
                updated_at=closed_at or resolved_at or created_at + timedelta(hours=2),
            )
            request.refresh_from_db()
            requests.append(request)
            technician = technicians_by_specialty[category_name]
            self._create_history(request, administrators[0], technician)
            self._create_assignment(request, administrators, technician, index, created_at)

        return requests

    def _priority_for(self, index, title):
        if "Exposed" in title or "Emergency" in title or "cracked" in title.lower():
            return MaintenanceRequest.Priority.URGENT
        return (
            MaintenanceRequest.Priority.LOW,
            MaintenanceRequest.Priority.MEDIUM,
            MaintenanceRequest.Priority.MEDIUM,
            MaintenanceRequest.Priority.HIGH,
        )[index % 4]

    def _status_path(self, final_status):
        paths = {
            MaintenanceRequest.Status.SUBMITTED: [MaintenanceRequest.Status.SUBMITTED],
            MaintenanceRequest.Status.UNDER_REVIEW: [
                MaintenanceRequest.Status.SUBMITTED,
                MaintenanceRequest.Status.UNDER_REVIEW,
            ],
            MaintenanceRequest.Status.ASSIGNED: [
                MaintenanceRequest.Status.SUBMITTED,
                MaintenanceRequest.Status.UNDER_REVIEW,
                MaintenanceRequest.Status.ASSIGNED,
            ],
            MaintenanceRequest.Status.IN_PROGRESS: [
                MaintenanceRequest.Status.SUBMITTED,
                MaintenanceRequest.Status.UNDER_REVIEW,
                MaintenanceRequest.Status.ASSIGNED,
                MaintenanceRequest.Status.IN_PROGRESS,
            ],
            MaintenanceRequest.Status.ON_HOLD: [
                MaintenanceRequest.Status.SUBMITTED,
                MaintenanceRequest.Status.UNDER_REVIEW,
                MaintenanceRequest.Status.ASSIGNED,
                MaintenanceRequest.Status.IN_PROGRESS,
                MaintenanceRequest.Status.ON_HOLD,
            ],
            MaintenanceRequest.Status.RESOLVED: [
                MaintenanceRequest.Status.SUBMITTED,
                MaintenanceRequest.Status.UNDER_REVIEW,
                MaintenanceRequest.Status.ASSIGNED,
                MaintenanceRequest.Status.IN_PROGRESS,
                MaintenanceRequest.Status.RESOLVED,
            ],
            MaintenanceRequest.Status.CLOSED: [
                MaintenanceRequest.Status.SUBMITTED,
                MaintenanceRequest.Status.UNDER_REVIEW,
                MaintenanceRequest.Status.ASSIGNED,
                MaintenanceRequest.Status.IN_PROGRESS,
                MaintenanceRequest.Status.RESOLVED,
                MaintenanceRequest.Status.CLOSED,
            ],
            MaintenanceRequest.Status.CANCELLED: [
                MaintenanceRequest.Status.SUBMITTED,
                MaintenanceRequest.Status.CANCELLED,
            ],
        }
        return paths[final_status]

    def _create_history(self, request, administrator, technician):
        path = self._status_path(request.status)
        actors = {
            MaintenanceRequest.Status.SUBMITTED: request.requester,
            MaintenanceRequest.Status.UNDER_REVIEW: administrator,
            MaintenanceRequest.Status.ASSIGNED: administrator,
            MaintenanceRequest.Status.IN_PROGRESS: technician,
            MaintenanceRequest.Status.ON_HOLD: technician,
            MaintenanceRequest.Status.RESOLVED: technician,
            MaintenanceRequest.Status.CLOSED: administrator,
            MaintenanceRequest.Status.CANCELLED: request.requester,
        }
        previous_status = ""
        for position, new_status in enumerate(path):
            history, _ = StatusHistory.objects.update_or_create(
                request=request,
                previous_status=previous_status,
                new_status=new_status,
                defaults={
                    "changed_by": actors[new_status],
                    "notes": f"Demo workflow update: {MaintenanceRequest.Status(new_status).label}.",
                },
            )
            StatusHistory.objects.filter(pk=history.pk).update(
                changed_at=request.created_at + timedelta(hours=position * 8)
            )
            previous_status = new_status

    def _create_assignment(self, request, administrators, technician, index, created_at):
        assignable_statuses = {
            MaintenanceRequest.Status.ASSIGNED,
            MaintenanceRequest.Status.IN_PROGRESS,
            MaintenanceRequest.Status.ON_HOLD,
            MaintenanceRequest.Status.RESOLVED,
            MaintenanceRequest.Status.CLOSED,
        }
        if request.status not in assignable_statuses:
            Assignment.objects.filter(request=request).update(is_active=False)
            return

        is_active = request.status in {
            MaintenanceRequest.Status.ASSIGNED,
            MaintenanceRequest.Status.IN_PROGRESS,
            MaintenanceRequest.Status.ON_HOLD,
        }
        assignment, _ = Assignment.objects.update_or_create(
            request=request,
            defaults={
                "technician": technician,
                "assigned_by": administrators[index % len(administrators)],
                "notes": "Assigned based on the technician's maintenance specialty and workload.",
                "accepted_at": created_at + timedelta(hours=10),
                "completed_at": request.resolved_at,
                "is_active": is_active,
            },
        )
        Assignment.objects.filter(pk=assignment.pk).update(
            assigned_at=created_at + timedelta(hours=8)
        )

    def _create_notifications(self, requests):
        for request in requests:
            is_read = request.status in {
                MaintenanceRequest.Status.RESOLVED,
                MaintenanceRequest.Status.CLOSED,
                MaintenanceRequest.Status.CANCELLED,
            }
            Notification.objects.update_or_create(
                recipient=request.requester,
                maintenance_request=request,
                notification_type=Notification.Type.STATUS_CHANGE,
                title=f"Request {request.reference_number} updated",
                defaults={
                    "message": f"Your maintenance request is now {request.get_status_display().lower()}.",
                    "is_read": is_read,
                    "read_at": timezone.now() if is_read else None,
                },
            )
            assignment = request.assignments.first()
            if assignment:
                Notification.objects.filter(
                    maintenance_request=request,
                    notification_type=Notification.Type.ASSIGNMENT,
                ).exclude(recipient=assignment.technician).delete()
                Notification.objects.update_or_create(
                    recipient=assignment.technician,
                    maintenance_request=request,
                    notification_type=Notification.Type.ASSIGNMENT,
                    title=f"Assignment {request.reference_number}",
                    defaults={
                        "message": f"You have been assigned to {request.title.lower()} at {request.facility}.",
                        "is_read": request.status not in {
                            MaintenanceRequest.Status.ASSIGNED,
                            MaintenanceRequest.Status.IN_PROGRESS,
                        },
                        "read_at": timezone.now()
                        if request.status not in {
                            MaintenanceRequest.Status.ASSIGNED,
                            MaintenanceRequest.Status.IN_PROGRESS,
                        }
                        else None,
                    },
                )

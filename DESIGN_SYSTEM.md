# CampusCare design system

**Design standards and implementation plan · December 4, 2026**

CampusCare should feel like a campus operations desk on the web and a field tool on Android. Use cool neutral surfaces, a deep teal action color, clear status labels, and restrained motion. Administrators should be able to scan a queue and find the next permitted action quickly. Requesters should be able to report an issue and check its progress. Technicians should be able to read the work order and update it comfortably on a phone.

## Design research

UI/UX Pro Max generated two candidates using `--design-system`. The web query, `public sector enterprise admin dashboard`, used variance 3 and density 8. It returned Minimalism & Swiss Style, a compact dashboard rhythm, and a data-focused type pairing. The Android query, `field service mobile productivity material`, used variance 3 and returned the same restrained style, a teal palette, and Roboto. Both candidates included acquisition-oriented page layouts. CampusCare adopts the grid, hierarchy, and density guidance, uses the existing Android teal as its shared accent, and organizes pages around authenticated work.

Focused searches returned responsive table handling, focusable web error summaries, actionable empty states, Android touch-target sizing, and Flutter guidance for `ColorScheme`, theme access, `Form`, and `LayoutBuilder`. The Flutter stack search yielded no specific match for keyboard safe areas. The safe-area guidance below comes from the skill's native interaction checklist. Django and Bootstrap use the general web findings. The Design System skill informed the token layers and component states. UI Styling informed the accessible form, table, and component composition patterns.

## Source audit

This audit covers templates, styles and scripts discoverable in the project, route and form bindings, Flutter screen and widget source, and the available request payload. It is a source review. Rendered layouts, assistive technology behavior, and device sizes still need runtime verification.

| Surface | Existing UI and findings |
|---|---|
| Web shell | [base.html](backend/maintenance/templates/maintenance/base.html) loads Bootstrap 5.3.3 from a CDN. The maintenance templates rely on Bootstrap utility classes. No project-owned stylesheet or JavaScript was found for these screens. Navigation has no active-page indicator and no skip link. The Admin link has the same visual prominence as the operational destinations. |
| Web sign-in | The [root route](backend/config/urls.py) uses Django Admin login with a dashboard return target. The bundled login template has labels, error output, CSRF, and the hidden return field. Its branding and form styling sit outside the maintenance shell. |
| Dashboard | [dashboard.html](backend/maintenance/templates/maintenance/dashboard.html) gives the lifetime total and four workflow counts equal visual weight. The recent-request table is functional, but status is plain text and the queue link carries most of the page's action hierarchy. |
| Request queue | [request_list.html](backend/maintenance/templates/maintenance/request_list.html) has working GET filters and a responsive table wrapper. Search and status labels are visually hidden, there is no clear-filters shortcut, six columns compete on narrow screens, and the same empty message covers filtered and unfiltered views. The current view returns at most 100 rows. |
| Request detail | [request_detail.html](backend/maintenance/templates/maintenance/request_detail.html) has a useful two-column split on larger screens, but every status uses the same blue badge and history reads as a flat list. Both forms render `id_notes` when visible together, so labels can target the wrong control. POST failures currently arrive through Django messages after a redirect. |
| Flutter foundation and sign-in | [main.dart](mobile/lib/main.dart#L116) defines a single seeded theme with no shared component styles or status tokens. Session restoration shows an unlabeled spinner. Sign-in has a centered, width-limited column and labeled fields, but the column has no scroll fallback for a keyboard or large text. The button disables during submission without changing its label. |
| Flutter request lists | Both roles use one screen. The role subtitle and Requester-only creation action already reflect permissions. Rows expose raw status values, refresh replaces the list with a spinner, errors are bare text, and the empty state gives no role-specific next step. |
| Flutter request detail | Current status is only partly humanized. Priority and history statuses appear as raw values, and the history UI omits timestamps already supplied by the API. The Technician confirmation flow and pending-action lockout are useful. Failed updates surface both a persistent inline message and a snackbar, which can duplicate announcements. |
| Flutter new request | Facility and category options come from the live API. As they load, the UI can look like a form with empty selectors. The form uses one generic required-fields message, lacks a catalog retry action, and returns to the list without confirming submission. |

## Shared foundations

The administrator workspace uses a navy navigation rail (`#14213D`) with white text and gold active indicators (`#FCA311`). On the dashboard, Submitted and Under review share a prominent triage panel. The three other counts sit in a separate volume panel. Request tables lead with the linked issue title and keep the reference directly beneath it. Queue filters and the result count sit inside the results panel.

Use three token layers. Primitives hold raw values. Semantic tokens express roles such as `action.primary`, `text.secondary`, and `status.hold`. Component values reference those roles for elements such as the primary button and status chip. On web, expose semantic values as CSS custom properties and map them to Tailwind utilities and component rules. In Flutter, use Material 3 `ColorScheme` and `TextTheme`, component themes for standard widgets, and shared theme tokens for status and spacing.

### Light palette

| Role | Value | Use |
|---|---|---|
| Canvas / surface | `#E5E5E5` / `#FFFFFF` | Page background / cards, dialogs, and forms |
| Text / secondary text | `#000000` / `#14213D` | Titles and reading text / supporting details |
| Divider / control outline | `#B7BEC9` / `#52627B` | Decorative separators / control boundaries where needed |
| Primary / on primary | `#14213D` / `#FFFFFF` | Primary actions and navigation |
| Accent / on accent | `#FCA311` / `#000000` | Focused highlights and accent actions |
| Primary hover / pressed | `#24385F` / `#0C1426` | Web pointer and press feedback with white text |
| Focus | `#14213D` on light surfaces, `#FCA311` on navy surfaces | Visible focus ring with sufficient contrast |

Use text on every status and priority chip. Reserve strong warning and error colors for meaning. Keep chips visually distinct from clickable filters.

| Meaning | Foreground | Container |
|---|---|---|
| Submitted, Assigned | `#164E63` | `#E0F2FE` |
| Under review, In progress | `#3730A3` | `#EEF2FF` |
| On hold, High priority | `#78350F` | `#FEF3C7` |
| Resolved, success | `#166534` | `#DCFCE7` |
| Closed, Cancelled, Low and Medium priority | `#334155` | `#F1F5F9` |
| Urgent and error | `#991B1B` | `#FEE2E2` |

Target 4.5:1 for all normal text and 3:1 for essential control boundaries, focus indicators, and informative icons against adjacent colors. The listed foreground/background pairs were checked in isolation. Rendered composites, hover states, and any later dark palette need their own verification.

### Type, spacing, and layout

| Standard | Administrative web | Flutter Android |
|---|---|---|
| Typeface | Use `system-ui`, with Roboto and platform sans-serif fallbacks. Use tabular numerals for counts and compact references. | Use Android's default Roboto with Material 3 text roles. Allow system text scaling. |
| Type scale | Page title 32/40 at weight 650, section title 20/28 at 600, body 16/24, table and controls 14/20, short secondary metadata 13/18. Express sizes in rem. | Screen title 28/36, section title 20/28, body 16/24, supporting text 14/20, labels 14/20 at medium weight. Allow multiline layouts to grow. |
| Spacing | Use 4, 8, 12, 16, 24, 32, and 48 px equivalents. Use 16 px compact gutters, 24–32 px desktop gutters, and 16–24 px card padding. | Use the same scale in dp. Start with 16 dp phone gutters and 24 dp on wider windows. Use safe-area insets and pad scrolling content below fixed actions. |
| Shape and elevation | Use 8 px control radii, 12 px panel radii, and pill status labels. Use borders to group surfaces and a subtle shadow for overlays. | Use 12 dp field radii, 16 dp card radii, and platform Material 3 shapes for buttons and dialogs. Use tonal surface separation and reserve elevation for overlays or the FAB. |
| Responsive layout | Stack content under 768 px. Introduce a two-column detail layout and persistent navigation from 992 px where space allows. Adapt the queue to labeled cards on compact screens, with a contained scroll region available for tabular views. | Use constraints for wider and landscape layouts. Keep forms around 480 dp and reading content around 680 dp on wide screens. Scroll under the keyboard and test action wrapping. |
| Icons | Use a consistent outline family. Reuse approved assets or locally reviewed inline SVG where needed. | Use built-in Material icons with matching meanings. Use 20–24 dp glyphs in 48 dp or larger touch targets. |

Use icons for familiar actions such as search, back, refresh, sign out, and adding a request. Give icon-only controls accessible names and pair critical actions with visible text. Hide decorative icons from assistive technology. Aim for 44 px web control heights, including a minimum 24 CSS px target for compact inline controls where applicable. Keep keyboard focus visible and clear of sticky regions.

## Components and feedback

| Component or state | Standard |
|---|---|
| Navigation and page header | Show the current destination in text and with a selected state. On web use a skip link, one page heading, and a clear path back from detail. On Android use the app bar and system Back. Use a role-specific list title and Requester-only creation action. |
| Buttons | Use one filled primary action per form or action group. Secondary actions use outlined or text variants. Provide hover, focus, pressed, disabled, and submitting states. Keep progress labels specific, such as “Saving status…” or “Submitting request…”. |
| Fields | Use persistent labels, optional-field indicators, and adjacent help or errors. Give the admin notes fields unique IDs and preserve their POST names. Style existing server flash messages visibly after redirect. For field errors available on the same web page, announce a focused summary linked to invalid fields. In Flutter use `Form` validators and expose the first invalid field without clearing user input. |
| Queue row and request card | Lead with title or reference, then location or date when available and the text status. Keep priority distinct. Use real links in the web table, scoped column headers, and semantic tap targets in Flutter. Preserve the same information and actions at compact widths. |
| Status history | Use an ordered timeline with text status, timestamp, and notes. Display the actor where a display name is available. Let notes wrap and announce entries in reading order. |
| Loading and refreshing | Use labeled progress for session restore and initial load. Keep existing results visible during a refresh when available. Give pending mutations a local progress indication and prevent accidental duplicate activation while in flight. |
| Empty | Distinguish “No requests yet” from “No requests match these filters.” Offer Clear filters, New request for Requesters, or Refresh when appropriate to the role and screen. |
| Error and success | State what failed and offer a relevant retry where safe. Preserve drafts on failed submission and retain the last confirmed status on failed updates. Confirm successful submission and status changes once with a live status message or snackbar. Use persistent inline text for errors requiring action. |
| Motion | Use 120–180 ms state transitions for color or opacity and native Android navigation transitions. Respect reduced motion. Keep controls stationary during state changes. |

## Page-by-page redesign

| Page | Proposed layout and behavior | Existing integration |
|---|---|---|
| Web sign-in | Center a compact CampusCare sign-in panel with institutional heading, visible labels, password-manager support, and clear invalid-credential feedback. | Keep Django Admin authentication, CSRF, existing form fields, permission feedback, and the `next` redirect. Style via template overrides. |
| Web dashboard | Prioritize Submitted and Under review counts, retain the total and remaining existing metrics, and place one clear Requests action above the recent queue. Use scan-friendly rows and shared status labels. | Use existing counts and the eight recent requests. Status metric links may use the queue's existing `status` parameter. |
| Web request queue | Use a labeled search/filter bar, visible active filters, clear/reset, readable rows, and compact cards at narrow widths. Present a helpful filtered empty state. | Keep GET parameters `q` and `status`, existing result order, and the current 100-row cap. Show displayed records without implying a total the view does not supply. |
| Web request detail, assignment, and status | Put reference, title, status, and priority at the top. Group issue and location details above the history timeline. Place assignment and status in an action column on wide screens. On narrow screens place applicable actions after the summary and before history. Show current technician or an explicit unassigned state. | Keep both POST endpoints, CSRF, existing field names, permitted transitions, current assignment, audit history, and Django flash messages. |
| Django Admin utility | Keep the existing entry for authorized staff and label it as a secondary site administration destination. Apply CampusCare branding to the sign-in surface. | Django Admin remains the existing model-management interface with its own permissions. |
| Flutter session restore and sign-in | Use a branded, scrollable sign-in layout with a compact header, labeled fields, keyboard traversal, autofill, and clear pending and error states. | Preserve secure session restoration, sign-in, and routing. |
| Flutter Requester list | Title the screen “My requests.” Use cards with title, reference, and status, a visible New request action, and a first-request empty state. | Preserve the role-scoped request API, refresh, details navigation, and sign-out. |
| Flutter Technician list | Title the screen “Assigned requests.” Give status and priority prominence, and add a useful no-assignments state. | Use existing scoped data and retain refresh and sign-out. |
| Flutter request detail | Group the issue description and metadata, then show status history with timestamps. Present the applicable Technician action beside the status context and retain confirmation with current and proposed status. | Use the current response fields, transition call, and role/status checks. Show only meaningful display names available from existing data. |
| Flutter new request | Use one scrollable form with location and category grouped together, then issue title and description. Distinguish catalog loading, catalog errors, validation, and submission. Confirm the live submission when returning to the list. | Preserve the existing facility and category APIs and the four-field request payload. Retain entered values during retries. |

## Implementation order and acceptance

1. Establish the web shell, Flutter theme, and shared token mappings. Review the web dashboard and Flutter list as the first examples of each platform's density and hierarchy.
2. Apply the same components to sign-in, queue, request details, history, and assignment/status actions. Then update Flutter submission and role-specific feedback states.
3. Verify the administrator journey from sign-in through queue navigation, filtering, assignment, and status updates. Verify Requester sign-in, submission and tracking, and Technician sign-in and permitted transitions. Include wrong-role access, invalid forms, and failed updates. Run the existing Django checks and tests and Flutter analysis and tests when implementation begins.
4. Check web at 375, 768, 1024, and 1440 px and at increased zoom. Check Android on a narrow phone, landscape, large text, keyboard open, and with TalkBack. Verify focus order, announcements, reduced motion, readable status labels, and safe-area spacing against actual rendered screens.

Implement through Django Templates, Bootstrap, project CSS, and Flutter's built-in Material components. Use existing data and preserve authentication, authorization, request and attachment behavior, transition rules, and assignment and status history. The proposal requires no API or schema change and no additional packages.

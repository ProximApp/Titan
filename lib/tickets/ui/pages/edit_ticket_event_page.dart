import 'package:collection/collection.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:titan/tools/ui/heroicons.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/l10n/app_localizations.dart';
import 'package:titan/navigation/ui/scroll_to_hide_navbar.dart';
import 'package:titan/tickets/adapters/category.dart';
import 'package:titan/tickets/adapters/ticket_event.dart';
import 'package:titan/tickets/providers/selected_ticket_event_provider.dart';
import 'package:titan/tickets/providers/store_tickets_list_provider.dart';
import 'package:titan/tickets/providers/open_ticket_event_list_provider.dart';
import 'package:titan/tickets/providers/ticket_event_provider.dart';
import 'package:titan/tickets/tools/names.dart';
import 'package:titan/tickets/tools/prices.dart';
import 'package:titan/tickets/ui/components/edit_ticket_event_helpers.dart';
import 'package:titan/tickets/ui/components/read_only_banner.dart';
import 'package:titan/tickets/ui/components/stats_card.dart';
import 'package:titan/tickets/ui/components/switch_row.dart';
import 'package:titan/tickets/ui/components/ticket_event_status_chip.dart';
import 'package:titan/tickets/ui/tickets_module.dart';
import 'package:titan/tools/amount.dart';
import 'package:titan/tools/constants.dart';
import 'package:titan/tools/functions.dart';
import 'package:titan/tools/ui/styleguide/bottom_modal_template.dart';
import 'package:titan/tools/ui/styleguide/button.dart';
import 'package:titan/tools/ui/styleguide/date_entry.dart';
import 'package:titan/tools/ui/styleguide/text_entry.dart';

class EditTicketEventPage extends HookConsumerWidget {
  const EditTicketEventPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedId = ref.watch(selectedTicketEventIdProvider);
    final ticketEventNotifier = ref.watch(ticketEventProvider.notifier);

    useEffect(() {
      if (selectedId != null) {
        ticketEventNotifier.loadTicketEvent(selectedId);
      }
      return null;
    }, [selectedId]);

    if (selectedId == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => QR.back());
      return const SizedBox.shrink();
    }

    return Theme(
      data: Theme.of(context).copyWith(
        colorScheme: Theme.of(context).colorScheme
            .copyWith(primary: ColorConstants.main),
      ),
      child: ref
          .watch(ticketEventProvider)
          .when(
            data: (ticketEvent) =>
                _EditTicketEventForm(ticketEvent: ticketEvent),
            loading: () => const TicketTemplate(
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (e, _) => TicketTemplate(
              child: Center(
                child: Text(
                  e.toString(),
                  style: const TextStyle(color: ColorConstants.error),
                ),
              ),
            ),
          ),
    );
  }
}

class _EditTicketEventForm extends HookConsumerWidget {
  final EventAdmin ticketEvent;

  const _EditTicketEventForm({required this.ticketEvent});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final ticketEventNotifier = ref.watch(ticketEventProvider.notifier);
    final locale = Localizations.localeOf(context).toString();
    final dateFormatter = DateFormat('dd/MM/yyyy HH:mm', locale.toString());

    // Once tickets are sold or held in a checkout the event can no longer be
    // deleted, and its questions are frozen because answers already exist.
    final soldOrPending =
        ticketEvent.ticketsSold + ticketEvent.ticketsInCheckout;
    final canDeleteEvent = soldOrPending == 0;

    final formKey = useMemoized(GlobalKey<FormState>.new);

    // Controllers pour les champs principaux
    final titleController = useTextEditingController(text: ticketEvent.name);
    final placesController = useTextEditingController(
      text: ticketEvent.quota?.toString() ?? '',
    );
    final initialStartDate = dateFormatter.format(ticketEvent.openDatetime);
    final initialEndDate = ticketEvent.closeDatetime != null
        ? dateFormatter.format(ticketEvent.closeDatetime!)
        : '';
    final startDateController = useTextEditingController(
      text: initialStartDate,
    );
    final endDateController = useTextEditingController(text: initialEndDate);
    // The date rows show their value as a subtitle, so they have to rebuild
    // when the picker writes back into the controller.
    final startDate = useValueListenable(startDateController).text;
    final endDate = useValueListenable(endDateController).text;

    // Field edits are staged here and written back by the save button, unlike
    // adding and removing an item which the backend has to arbitrate straight
    // away.
    final categories = useState<List<CategoryAdmin>>(ticketEvent.categories);
    final sessions = useState<List<SessionAdmin>>(ticketEvent.sessions);
    final questions = useState<List<QuestionAdmin>>(ticketEvent.questions);

    final disabled = useState(ticketEvent.disabled);

    // An add or a delete reshapes the event under us, so the staged copies and
    // the row controllers are re-seeded from the server whenever the set of
    // ids changes. Pending edits to the other rows are dropped with them.
    final categoryIds = ticketEvent.categories.map((c) => c.id).join(',');
    final sessionIds = ticketEvent.sessions.map((s) => s.id).join(',');
    final questionIds = ticketEvent.questions.map((q) => q.id).join(',');
    useEffect(() {
      categories.value = ticketEvent.categories;
      return null;
    }, [categoryIds]);
    useEffect(() {
      sessions.value = ticketEvent.sessions;
      return null;
    }, [sessionIds]);
    useEffect(() {
      questions.value = ticketEvent.questions;
      return null;
    }, [questionIds]);

    /// The event as the provider currently holds it. Each save step merges into
    /// the previous one, so the stale [ticketEvent] must not be reused.
    EventAdmin? latestEvent() => ref.read(ticketEventProvider).asData?.value;

    Future<void> pickDate(TextEditingController controller) async {
      final picked = await pickFullDate(context);
      if (picked == null || !context.mounted) return;
      controller.text = dateFormatter.format(picked);
    }

    // Read beforehand: a deletion unmounts this form.
    final openTicketEventsNotifier = ref.read(
      openTicketEventListProvider.notifier,
    );
    final storeTicketEventListNotifier = ref.read(
      storeTicketEventListProvider.notifier,
    );
    Future<void> reloadLists() => Future.wait([
      openTicketEventsNotifier.loadOpenTicketEvents(),
      storeTicketEventListNotifier.refresh(),
    ]);

    Future<void> save() async {
      if (titleController.text.trim().isEmpty) {
        displayToast(context, TypeMsg.error, l10n.ticketsTitleRequired);
        return;
      }
      if (startDateController.text.trim().isEmpty) {
        displayToast(context, TypeMsg.error, l10n.ticketsStartDateRequired);
        return;
      }

      final DateTime openDatetime;
      DateTime? closeDatetime;
      try {
        // An untouched date is sent back as it was, seconds included.
        openDatetime = startDateController.text == initialStartDate
            ? ticketEvent.openDatetime
            : dateFormatter.parse(startDateController.text);
        if (endDateController.text.trim().isNotEmpty) {
          closeDatetime = endDateController.text == initialEndDate
              ? ticketEvent.closeDatetime
              : dateFormatter.parse(endDateController.text);
        }
      } catch (e) {
        displayToast(context, TypeMsg.error, "${l10n.othersError}: $e");
        return;
      }
      // Events saved with such dates before they were refused can still be
      // edited otherwise.
      final areDatesEdited =
          openDatetime != ticketEvent.openDatetime ||
          closeDatetime != ticketEvent.closeDatetime;
      if (areDatesEdited &&
          closeDatetime != null &&
          !closeDatetime.isAfter(openDatetime)) {
        displayToast(context, TypeMsg.error, l10n.ticketsCloseBeforeOpening);
        return;
      }
      if (!formKey.currentState!.validate()) {
        displayToast(context, TypeMsg.error, l10n.ticketsInvalidFields);
        return;
      }
      // The form only lets an empty quota or a number through.
      final quota = int.tryParse(placesController.text);

      final success = await ticketEventNotifier.editTicketEvent(
        ticketEvent
            .copyWith(
              name: titleController.text.trim(),
              openDatetime: openDatetime,
              closeDatetime: closeDatetime,
              disabled: disabled.value,
            )
            // Unlike copyWith, this one can empty the quota.
            .copyWithWrapped(quota: Wrapped.value(quota)),
      );
      if (!context.mounted) return;
      if (!success) {
        showEditError(context, l10n);
        return;
      }

      for (final category in categories.value) {
        final original = ticketEvent.categories.firstWhereOrNull(
          (c) => c.id == category.id,
        );
        if (original == null || original == category) continue;
        final event = latestEvent();
        if (event == null) break;
        final ok = await ticketEventNotifier.updateCategory(event, category);
        if (!context.mounted) return;
        if (!ok) {
          showEditError(context, l10n);
          return;
        }
      }

      for (final session in sessions.value) {
        final original = ticketEvent.sessions.firstWhereOrNull(
          (s) => s.id == session.id,
        );
        if (original == null || original == session) continue;
        final event = latestEvent();
        if (event == null) break;
        final ok = await ticketEventNotifier.updateSession(event, session);
        if (!context.mounted) return;
        if (!ok) {
          showEditError(context, l10n);
          return;
        }
      }

      for (final question in questions.value) {
        final original = ticketEvent.questions.firstWhereOrNull(
          (q) => q.id == question.id,
        );
        if (original == null || original == question) continue;
        final event = latestEvent();
        if (event == null) break;
        final ok = await ticketEventNotifier.updateQuestion(event, question);
        if (!context.mounted) return;
        if (!ok) {
          showEditError(context, l10n, reason: l10n.ticketsReadOnlyDueAnswers);
          return;
        }
      }

      if (!context.mounted) return;
      displayToast(context, TypeMsg.msg, l10n.ticketsEditSuccess);
      await reloadLists();
      if (!context.mounted) return;
      Navigator.of(context).pop();
    }

    Future<void> deleteEvent() async {
      if (!await showDeleteConfirm(context, ref)) return;
      if (!context.mounted) return;

      // A successful delete leaves the provider with nothing to show, which
      // unmounts this form, so the way out has to be captured beforehand.
      final navigator = Navigator.of(context);
      final navigatorContext = navigator.context;

      final success = await ticketEventNotifier.deleteEvent(ticketEvent.id);

      if (!success) {
        if (!context.mounted) return;
        showEditError(context, l10n, reason: l10n.ticketsCannotDeleteDueSales);
        return;
      }

      await reloadLists();
      if (!navigatorContext.mounted) return;
      displayToast(
        navigatorContext,
        TypeMsg.msg,
        l10n.ticketsDeleteEventSuccess,
      );
      navigator.pop();
    }

    final scrollController = useScrollController();

    return TicketTemplate(
      child: Form(
        key: formKey,
        child: ScrollToHideNavbar(
          controller: scrollController,
          child: SingleChildScrollView(
            controller: scrollController,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.ticketsEditTitle,
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: ColorConstants.title,
                            ),
                          ),
                          Text(
                            ticketEvent.name,
                            style: const TextStyle(
                              fontSize: 14,
                              color: ColorConstants.onTertiary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    TicketEventStatusChip(status: ticketEvent.status),
                  ],
                ),
                const SizedBox(height: 16),
                // Same card as the results page, so both screens report the sales
                // the same way.
                StatsCard(
                  ticketsSold: ticketEvent.ticketsSold,
                  ticketsInCheckout: ticketEvent.ticketsInCheckout,
                  quota: ticketEvent.quota,
                ),
                const SizedBox(height: 24),
                TextEntry(
                  maxLines: 1,
                  label: l10n.ticketsTitleLabel,
                  controller: titleController,
                  onChanged: (_) {},
                ),
                const SizedBox(height: 16),
                TextEntry(
                  maxLines: 1,
                  label: l10n.ticketsPlacesLabel,
                  controller: placesController,
                  keyboardType: TextInputType.number,
                  canBeEmpty: true,
                  isInt: true,
                  onChanged: (_) {},
                ),
                const SizedBox(height: 24),
                DateEntry(
                  title: l10n.ticketsStartDateLabel,
                  subtitle: startDate.isEmpty
                      ? l10n.ticketsDateNotSet
                      : startDate,
                  onTap: () => pickDate(startDateController),
                ),
                DateEntry(
                  title: l10n.globalOptionnal(l10n.ticketsEndDateLabel),
                  subtitle: endDate.isEmpty ? l10n.ticketsDateNotSet : endDate,
                  onTap: () => pickDate(endDateController),
                ),
                const SizedBox(height: 8),
                SwitchRow(
                  title: disabled.value
                      ? l10n.ticketsEventDeactivated
                      : l10n.ticketsEventActivated,
                  subtitle: l10n.ticketsCloseEventHint,
                  value: !disabled.value,
                  onChanged: (value) => disabled.value = !value,
                ),
                const SizedBox(height: 16),
                _EditCategoriesSection(
                  key: ValueKey('categories:$categoryIds'),
                  event: ticketEvent,
                  categories: categories.value,
                  onChanged: (value) => categories.value = value,
                ),
                const SizedBox(height: 16),
                _EditSessionsSection(
                  key: ValueKey('sessions:$sessionIds'),
                  event: ticketEvent,
                  sessions: sessions.value,
                  onChanged: (value) => sessions.value = value,
                ),
                const SizedBox(height: 16),
                _EditQuestionsSection(
                  key: ValueKey('questions:$questionIds'),
                  event: ticketEvent,
                  questions: questions.value,
                  locked: !canDeleteEvent,
                  onChanged: (value) => questions.value = value,
                ),
                const SizedBox(height: 24),
                Button(text: l10n.ticketsSaveChanges, onPressed: save),
                const SizedBox(height: 24),
                if (!canDeleteEvent)
                  ReadOnlyBanner(message: l10n.ticketsCannotDeleteDueSales),
                Button.danger(
                  text: l10n.ticketsDeleteEvent,
                  disabled: !canDeleteEvent,
                  onPressed: deleteEvent,
                ),
                const SizedBox(height: 80),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── Edit Categories Section ──────────────────────────────────────────────────

class _EditCategoriesSection extends ConsumerWidget {
  final EventAdmin event;
  final List<CategoryAdmin> categories;
  final ValueChanged<List<CategoryAdmin>> onChanged;

  const _EditCategoriesSection({
    super.key,
    required this.event,
    required this.categories,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final ticketEventNotifier = ref.watch(ticketEventProvider.notifier);

    Future<void> addCategory() async {
      // The shared modal helper drops whatever the sheet pops with, so the form
      // hands its result back through a callback instead.
      _CategoryFormResult? result;
      await showCustomBottomModal(
        context: context,
        ref: ref,
        modal: _AddCategoryModal(
          tariffIndex: categories.length + 1,
          onSubmit: (value) => result = value,
        ),
      );
      final submitted = result;
      if (submitted == null || !context.mounted) return;

      final created = await ticketEventNotifier.createCategory(
        event,
        CategoryCreate(
          name: submitted.name,
          price: submitted.price,
          quota: submitted.quota,
          requiredMembership: null,
        ),
      );
      if (!context.mounted) return;
      if (created == null) {
        showEditError(context, l10n);
        return;
      }
      displayToast(context, TypeMsg.msg, l10n.ticketsEditSuccess);
    }

    Future<void> deleteCategory(CategoryAdmin category) async {
      if (!await showDeleteConfirm(context, ref)) return;
      if (!context.mounted) return;

      final success = await ticketEventNotifier.deleteCategory(
        event,
        category.id,
      );
      if (!context.mounted) return;
      if (!success) {
        showEditError(context, l10n, reason: l10n.ticketsCannotDeleteDueSales);
        return;
      }
      displayToast(context, TypeMsg.msg, l10n.ticketsEditSuccess);
    }

    return SectionCard(
      title: l10n.ticketsTariffs,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (index, category) in categories.indexed)
            _CategoryRow(
              key: ValueKey(category.id),
              index: index,
              category: category,
              onChanged: (updated) => onChanged([
                for (final c in categories) c.id == updated.id ? updated : c,
              ]),
              onDelete: () => deleteCategory(category),
            ),
          TextButton.icon(
            onPressed: addCategory,
            icon: const HeroIcon(HeroIcons.plus, size: 18),
            label: Text(l10n.ticketsAddCategory),
            style: TextButton.styleFrom(foregroundColor: ColorConstants.main),
          ),
        ],
      ),
    );
  }
}

class _CategoryRow extends HookWidget {
  final int index;
  final CategoryAdmin category;
  final ValueChanged<CategoryAdmin> onChanged;
  final VoidCallback onDelete;

  const _CategoryRow({
    super.key,
    required this.index,
    required this.category,
    required this.onChanged,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    // A tariff that has already been bought into can no longer be renamed,
    // repriced or removed.
    final locked = category.ticketsSold + category.ticketsInCheckout > 0;
    final nameController = useTextEditingController(text: category.name);
    final priceController = useTextEditingController(
      text: category.priceInEuros.toString(),
    );
    final quotaController = useTextEditingController(
      text: category.quota?.toString() ?? '',
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (locked) ...[const ReadOnlyBanner(), const SizedBox(height: 8)],
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 2,
                child: TextEntry(
                  label: l10n.ticketsTariffLabel(index + 1),
                  controller: nameController,
                  noValueError: l10n.othersNoValue,
                  validator: (value) => blankNameError(l10n, value),
                  enabled: !locked,
                  onChanged: (value) =>
                      onChanged(category.copyWith(name: value)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 1,
                child: TextEntry(
                  label: l10n.ticketsPriceLabel,
                  controller: priceController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  noValueError: l10n.othersNoValue,
                  enabled: !locked,
                  validator: (value) => categoryPriceError(l10n, value),
                  onChanged: (value) {
                    // An unreadable price is not staged: the form refuses to
                    // save until it is corrected.
                    final price = parseEurosToCents(value);
                    if (price == null) return;
                    onChanged(category.copyWith(price: price));
                  },
                ),
              ),
              if (!locked)
                IconButton(
                  onPressed: onDelete,
                  icon: const HeroIcon(
                    HeroIcons.minusCircle,
                    size: 22,
                    color: ColorConstants.error,
                  ),
                  tooltip: l10n.ticketsDeleteCategory,
                ),
            ],
          ),
          const SizedBox(height: 8),
          TextEntry(
            label: l10n.ticketsQuotaLabel,
            controller: quotaController,
            keyboardType: TextInputType.number,
            canBeEmpty: true,
            isInt: true,
            enabled: !locked,
            onChanged: (value) => onChanged(
              category.copyWithWrapped(
                quota: Wrapped.value(
                  value.isEmpty ? null : int.tryParse(value) ?? category.quota,
                ),
              ),
            ),
          ),
          SwitchRow(
            title: category.disabled
                ? l10n.ticketsCategoryDeactivated
                : l10n.ticketsCategoryActivated,
            value: !category.disabled,
            onChanged: (value) =>
                onChanged(category.copyWith(disabled: !value)),
          ),
          Text(
            '${category.ticketsSold} ${l10n.ticketsTicketsSold.toLowerCase()}, ${category.ticketsInCheckout} ${l10n.ticketsTicketsInCheckout.toLowerCase()}',
            style: const TextStyle(
              fontSize: 11,
              color: ColorConstants.onTertiary,
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryFormResult {
  const _CategoryFormResult({
    required this.name,
    required this.price,
    required this.quota,
  });

  final String name;

  /// In cents.
  final int price;
  final int? quota;
}

class _AddCategoryModal extends HookWidget {
  const _AddCategoryModal({required this.tariffIndex, required this.onSubmit});

  final int tariffIndex;
  final ValueChanged<_CategoryFormResult> onSubmit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final formKey = useMemoized(GlobalKey<FormState>.new);
    final nameController = useTextEditingController();
    final priceController = useTextEditingController(text: '0');
    final quotaController = useTextEditingController();

    return BottomModalTemplate(
      title: l10n.ticketsAddCategory,
      child: Form(
        key: formKey,
        child: Column(
          children: [
            TextEntry(
              maxLines: 1,
              label: l10n.ticketsTariffLabel(tariffIndex),
              controller: nameController,
              noValueError: l10n.othersNoValue,
              validator: (value) => blankNameError(l10n, value),
              onChanged: (_) {},
            ),
            const SizedBox(height: 8),
            TextEntry(
              label: l10n.ticketsPriceLabel,
              controller: priceController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              noValueError: l10n.othersNoValue,
              validator: (value) => categoryPriceError(l10n, value),
              onChanged: (_) {},
            ),
            const SizedBox(height: 8),
            TextEntry(
              label: l10n.ticketsQuotaLabel,
              controller: quotaController,
              keyboardType: TextInputType.number,
              canBeEmpty: true,
              isInt: true,
              onChanged: (_) {},
            ),
            const SizedBox(height: 24),
            Button(
              text: l10n.ticketsAddCategory,
              onPressed: () {
                if (!formKey.currentState!.validate()) return;
                Navigator.of(context).pop();
                onSubmit(
                  _CategoryFormResult(
                    name: nameController.text.trim(),
                    price: parseEurosToCents(priceController.text)!,
                    quota: int.tryParse(quotaController.text),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

// ── Edit Sessions Section ────────────────────────────────────────────────────

class _EditSessionsSection extends ConsumerWidget {
  final EventAdmin event;
  final List<SessionAdmin> sessions;
  final ValueChanged<List<SessionAdmin>> onChanged;

  const _EditSessionsSection({
    super.key,
    required this.event,
    required this.sessions,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context);
    final ticketEventNotifier = ref.watch(ticketEventProvider.notifier);

    Future<void> addSession() async {
      _SessionFormResult? result;
      await showCustomBottomModal(
        context: context,
        ref: ref,
        modal: _AddSessionModal(
          sessionIndex: sessions.length + 1,
          onSubmit: (value) => result = value,
        ),
      );
      final submitted = result;
      if (submitted == null || !context.mounted) return;

      final DateTime startDatetime;
      try {
        startDatetime = DateTime.parse(
          processDateBackWithHourMaybe(submitted.dateText, locale.toString()),
        );
      } catch (e) {
        displayToast(context, TypeMsg.error, "${l10n.othersError}: $e");
        return;
      }

      final created = await ticketEventNotifier.createSession(
        event,
        SessionCreate(
          name: submitted.name,
          startDatetime: startDatetime,
          quota: submitted.quota,
        ),
      );
      if (!context.mounted) return;
      if (created == null) {
        showEditError(context, l10n);
        return;
      }
      displayToast(context, TypeMsg.msg, l10n.ticketsEditSuccess);
    }

    Future<void> deleteSession(SessionAdmin session) async {
      if (!await showDeleteConfirm(context, ref)) return;
      if (!context.mounted) return;

      final success = await ticketEventNotifier.deleteSession(
        event,
        session.id,
      );
      if (!context.mounted) return;
      if (!success) {
        showEditError(context, l10n, reason: l10n.ticketsCannotDeleteDueSales);
        return;
      }
      displayToast(context, TypeMsg.msg, l10n.ticketsEditSuccess);
    }

    return SectionCard(
      title: l10n.ticketsSessions,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (index, session) in sessions.indexed)
            _SessionRow(
              key: ValueKey(session.id),
              index: index,
              session: session,
              onChanged: (updated) => onChanged([
                for (final s in sessions) s.id == updated.id ? updated : s,
              ]),
              onDelete: () => deleteSession(session),
            ),
          TextButton.icon(
            onPressed: addSession,
            icon: const HeroIcon(HeroIcons.plus, size: 18),
            label: Text(l10n.ticketsAddSession),
            style: TextButton.styleFrom(foregroundColor: ColorConstants.main),
          ),
        ],
      ),
    );
  }
}

class _SessionRow extends HookWidget {
  final int index;
  final SessionAdmin session;
  final ValueChanged<SessionAdmin> onChanged;
  final VoidCallback onDelete;

  const _SessionRow({
    super.key,
    required this.index,
    required this.session,
    required this.onChanged,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context);
    final dateFormatter = DateFormat('dd/MM/yyyy HH:mm', locale.toString());
    // A session that has already been bought into can no longer be renamed,
    // rescheduled or removed.
    final locked = session.ticketsSold + session.ticketsInCheckout > 0;
    final nameController = useTextEditingController(text: session.name);
    final dateController = useTextEditingController(
      text: dateFormatter.format(session.startDatetime),
    );
    final quotaController = useTextEditingController(
      text: session.quota?.toString() ?? '',
    );
    final date = useValueListenable(dateController).text;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (locked) ...[const ReadOnlyBanner(), const SizedBox(height: 8)],
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextEntry(
                  label: l10n.ticketsSessionLabelNumbered(index + 1),
                  controller: nameController,
                  noValueError: l10n.othersNoValue,
                  validator: (value) => blankNameError(l10n, value),
                  enabled: !locked,
                  onChanged: (value) =>
                      onChanged(session.copyWith(name: value)),
                ),
              ),
              if (!locked)
                IconButton(
                  onPressed: onDelete,
                  icon: const HeroIcon(
                    HeroIcons.minusCircle,
                    size: 22,
                    color: ColorConstants.error,
                  ),
                  tooltip: l10n.ticketsDeleteSession,
                ),
            ],
          ),
          const SizedBox(height: 8),
          // A null onTap is what makes the row read-only: the picker is not
          // reachable, so no locked session can be rescheduled.
          DateEntry(
            title: l10n.ticketsDateLabel,
            subtitle: date.isEmpty ? l10n.ticketsDateNotSet : date,
            onTap: locked
                ? null
                : () async {
                    await getFullDate(context, dateController);
                    if (dateController.text.isEmpty) return;
                    onChanged(
                      session.copyWith(
                        startDatetime: DateTime.parse(
                          processDateBackWithHourMaybe(
                            dateController.text,
                            locale.toString(),
                          ),
                        ),
                      ),
                    );
                  },
          ),
          const SizedBox(height: 8),
          TextEntry(
            label: l10n.ticketsQuotaLabel,
            controller: quotaController,
            keyboardType: TextInputType.number,
            canBeEmpty: true,
            isInt: true,
            enabled: !locked,
            onChanged: (value) => onChanged(
              session.copyWithWrapped(
                quota: Wrapped.value(
                  value.isEmpty ? null : int.tryParse(value) ?? session.quota,
                ),
              ),
            ),
          ),
          SwitchRow(
            title: session.disabled
                ? l10n.ticketsSessionDeactivated
                : l10n.ticketsSessionActivated,
            value: !session.disabled,
            onChanged: (value) => onChanged(session.copyWith(disabled: !value)),
          ),
          Text(
            '${session.ticketsSold} ${l10n.ticketsTicketsSold.toLowerCase()}, ${session.ticketsInCheckout} ${l10n.ticketsTicketsInCheckout.toLowerCase()}',
            style: const TextStyle(
              fontSize: 11,
              color: ColorConstants.onTertiary,
            ),
          ),
        ],
      ),
    );
  }
}

class _SessionFormResult {
  const _SessionFormResult({
    required this.name,
    required this.dateText,
    required this.quota,
  });

  final String name;
  final String dateText;
  final int? quota;
}

class _AddSessionModal extends HookWidget {
  const _AddSessionModal({required this.sessionIndex, required this.onSubmit});

  final int sessionIndex;
  final ValueChanged<_SessionFormResult> onSubmit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final formKey = useMemoized(GlobalKey<FormState>.new);
    final nameController = useTextEditingController();
    final dateController = useTextEditingController();
    final quotaController = useTextEditingController();
    final date = useValueListenable(dateController).text;
    // The date row is not a form field, so its error is tracked here.
    final submitted = useState(false);

    return BottomModalTemplate(
      title: l10n.ticketsAddSession,
      child: Form(
        key: formKey,
        child: Column(
          children: [
            TextEntry(
              maxLines: 1,
              label: l10n.ticketsSessionLabelNumbered(sessionIndex),
              controller: nameController,
              noValueError: l10n.othersNoValue,
              validator: (value) => blankNameError(l10n, value),
              onChanged: (_) {},
            ),
            const SizedBox(height: 8),
            DateEntry(
              title: l10n.ticketsDateLabel,
              subtitle: date.isEmpty ? l10n.ticketsDateNotSet : date,
              onTap: () => getFullDate(context, dateController),
            ),
            if (submitted.value && date.isEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  l10n.toolDateRequired,
                  style: const TextStyle(
                    fontSize: 12,
                    color: ColorConstants.error,
                  ),
                ),
              ),
            const SizedBox(height: 8),
            TextEntry(
              label: l10n.ticketsQuotaLabel,
              controller: quotaController,
              keyboardType: TextInputType.number,
              canBeEmpty: true,
              isInt: true,
              onChanged: (_) {},
            ),
            const SizedBox(height: 24),
            Button(
              text: l10n.ticketsAddSession,
              onPressed: () {
                submitted.value = true;
                final fieldsAreValid = formKey.currentState!.validate();
                if (!fieldsAreValid || dateController.text.isEmpty) return;
                Navigator.of(context).pop();
                onSubmit(
                  _SessionFormResult(
                    name: nameController.text.trim(),
                    dateText: dateController.text,
                    quota: int.tryParse(quotaController.text),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

// ── Edit Questions Section ──────────────────────────────────────────────────

class _EditQuestionsSection extends ConsumerWidget {
  final EventAdmin event;
  final List<QuestionAdmin> questions;
  final ValueChanged<List<QuestionAdmin>> onChanged;

  /// Questions are frozen once attendees have answered them.
  final bool locked;

  const _EditQuestionsSection({
    super.key,
    required this.event,
    required this.questions,
    required this.onChanged,
    this.locked = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final ticketEventNotifier = ref.watch(ticketEventProvider.notifier);

    Future<void> addQuestion() async {
      _QuestionFormResult? result;
      await showCustomBottomModal(
        context: context,
        ref: ref,
        modal: _AddQuestionModal(
          questionIndex: questions.length + 1,
          onSubmit: (value) => result = value,
        ),
      );
      final submitted = result;
      if (submitted == null || !context.mounted) return;

      final created = await ticketEventNotifier.createQuestion(
        event,
        QuestionCreate(
          question: submitted.text,
          answerType: submitted.answerType,
          price: submitted.price,
          required: submitted.required,
        ),
      );
      if (!context.mounted) return;
      if (created == null) {
        showEditError(context, l10n);
        return;
      }
      displayToast(context, TypeMsg.msg, l10n.ticketsEditSuccess);
    }

    Future<void> deleteQuestion(QuestionAdmin question) async {
      if (!await showDeleteConfirm(context, ref)) return;
      if (!context.mounted) return;

      final success = await ticketEventNotifier.deleteQuestion(
        event,
        question.id,
      );
      if (!context.mounted) return;
      if (!success) {
        showEditError(
          context,
          l10n,
          reason: l10n.ticketsCannotDeleteDueAnswers,
        );
        return;
      }
      displayToast(context, TypeMsg.msg, l10n.ticketsEditSuccess);
    }

    return SectionCard(
      title: l10n.ticketsQuestions,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (locked) ...[
            ReadOnlyBanner(message: l10n.ticketsReadOnlyDueAnswers),
            const SizedBox(height: 16),
          ],
          for (final (index, question) in questions.indexed)
            _QuestionRow(
              key: ValueKey(question.id),
              index: index,
              question: question,
              locked: locked,
              onChanged: (updated) => onChanged([
                for (final q in questions) q.id == updated.id ? updated : q,
              ]),
              onDelete: () => deleteQuestion(question),
            ),
          if (!locked)
            TextButton.icon(
              onPressed: addQuestion,
              icon: const HeroIcon(HeroIcons.plus, size: 18),
              label: Text(l10n.ticketsAddQuestion),
              style: TextButton.styleFrom(foregroundColor: ColorConstants.main),
            ),
        ],
      ),
    );
  }
}

class _QuestionRow extends HookWidget {
  final int index;
  final QuestionAdmin question;
  final bool locked;
  final ValueChanged<QuestionAdmin> onChanged;
  final VoidCallback onDelete;

  const _QuestionRow({
    super.key,
    required this.index,
    required this.question,
    required this.locked,
    required this.onChanged,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final textController = useTextEditingController(text: question.question);
    final priceController = useTextEditingController(
      text: question.price == null ? '' : (question.price! / 100).toString(),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Card(
        margin: EdgeInsets.zero,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(
            color: ColorConstants.secondary.withValues(alpha: 0.3),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextEntry(
                      maxLines: 1,
                      label: l10n.ticketsQuestionLabel(index + 1),
                      controller: textController,
                      noValueError: l10n.othersNoValue,
                      validator: (value) => blankNameError(l10n, value),
                      enabled: !locked,
                      onChanged: (value) =>
                          onChanged(question.copyWith(question: value)),
                    ),
                  ),
                  if (!locked)
                    IconButton(
                      onPressed: onDelete,
                      icon: const HeroIcon(
                        HeroIcons.minusCircle,
                        size: 22,
                        color: ColorConstants.error,
                      ),
                      tooltip: l10n.ticketsDeleteQuestionTooltip,
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: DropdownButtonFormField<AnswerType>(
                      initialValue: question.answerType,
                      decoration: InputDecoration(
                        labelText: l10n.ticketsQuestionTypeLabel,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                      ),
                      items: _answerTypeItems(l10n),
                      onChanged: locked
                          ? null
                          : (value) {
                              if (value != null) {
                                onChanged(question.copyWith(answerType: value));
                              }
                            },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 1,
                    child: TextEntry(
                      label: l10n.ticketsPriceLabel,
                      controller: priceController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      canBeEmpty: true,
                      enabled: !locked,
                      validator: (value) => questionPriceError(l10n, value),
                      onChanged: (value) {
                        final price = parseEurosToCents(value);
                        if (price == null && value.isNotEmpty) return;
                        onChanged(
                          question.copyWithWrapped(price: Wrapped.value(price)),
                        );
                      },
                    ),
                  ),
                ],
              ),
              SwitchRow(
                title: l10n.ticketsQuestionRequiredLabel,
                value: question.required,
                onChanged: locked
                    ? null
                    : (value) => onChanged(question.copyWith(required: value)),
              ),
              SwitchRow(
                title: question.disabled
                    ? l10n.ticketsQuestionDeactivated
                    : l10n.ticketsQuestionActivated,
                value: !question.disabled,
                onChanged: locked
                    ? null
                    : (value) => onChanged(question.copyWith(disabled: !value)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

List<DropdownMenuItem<AnswerType>> _answerTypeItems(AppLocalizations l10n) => [
  DropdownMenuItem(
    value: AnswerType.text,
    child: Text(l10n.ticketsAnswerTypeText),
  ),
  DropdownMenuItem(
    value: AnswerType.number,
    child: Text(l10n.ticketsAnswerTypeNumber),
  ),
  DropdownMenuItem(
    value: AnswerType.boolean,
    child: Text(l10n.ticketsAnswerTypeBoolean),
  ),
];

class _QuestionFormResult {
  const _QuestionFormResult({
    required this.text,
    required this.answerType,
    required this.required,
    required this.price,
  });

  final String text;
  final AnswerType answerType;
  final bool required;

  /// In cents, or null for a free question.
  final int? price;
}

class _AddQuestionModal extends HookWidget {
  const _AddQuestionModal({
    required this.questionIndex,
    required this.onSubmit,
  });

  final int questionIndex;
  final ValueChanged<_QuestionFormResult> onSubmit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final formKey = useMemoized(GlobalKey<FormState>.new);
    final textController = useTextEditingController();
    final priceController = useTextEditingController();
    final answerType = useState(AnswerType.text);
    final required = useState(false);

    return BottomModalTemplate(
      title: l10n.ticketsAddQuestion,
      child: Form(
        key: formKey,
        child: Column(
          children: [
            TextEntry(
              maxLines: 1,
              label: l10n.ticketsQuestionLabel(questionIndex),
              controller: textController,
              noValueError: l10n.othersNoValue,
              validator: (value) => blankNameError(l10n, value),
              onChanged: (_) {},
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<AnswerType>(
              initialValue: answerType.value,
              decoration: InputDecoration(
                labelText: l10n.ticketsQuestionTypeLabel,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              items: _answerTypeItems(l10n),
              onChanged: (value) {
                if (value != null) answerType.value = value;
              },
            ),
            const SizedBox(height: 8),
            TextEntry(
              label: l10n.ticketsPriceLabel,
              controller: priceController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              canBeEmpty: true,
              validator: (value) => questionPriceError(l10n, value),
              onChanged: (_) {},
            ),
            SwitchRow(
              title: l10n.ticketsQuestionRequiredLabel,
              value: required.value,
              onChanged: (value) => required.value = value,
            ),
            const SizedBox(height: 24),
            Button(
              text: l10n.ticketsAddQuestion,
              onPressed: () {
                if (!formKey.currentState!.validate()) return;
                Navigator.of(context).pop();
                onSubmit(
                  _QuestionFormResult(
                    text: textController.text.trim(),
                    answerType: answerType.value,
                    required: required.value,
                    price: parseEurosToCents(priceController.text),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

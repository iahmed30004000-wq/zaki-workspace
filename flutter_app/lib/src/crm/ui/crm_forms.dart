import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../crm_models.dart';

typedef CustomerFields = ({String name, String company, String email, String phone, String notes});

/// The customer's form (new or edit): name, company, phone, e-mail, notes. Returns null when cancelled.
Future<CustomerFields?> askCustomer(BuildContext context, {Customer? existing}) {
  return showDialog<CustomerFields>(context: context, builder: (context) => _CustomerDialog(existing: existing));
}

class _CustomerDialog extends StatefulWidget {
  const _CustomerDialog({this.existing});
  final Customer? existing;

  @override
  State<_CustomerDialog> createState() => _CustomerDialogState();
}

class _CustomerDialogState extends State<_CustomerDialog> {
  late final TextEditingController _name = TextEditingController(text: widget.existing?.name ?? '');
  late final TextEditingController _company = TextEditingController(text: widget.existing?.company ?? '');
  late final TextEditingController _phone = TextEditingController(text: widget.existing?.phone ?? '');
  late final TextEditingController _email = TextEditingController(text: widget.existing?.email ?? '');
  late final TextEditingController _notes = TextEditingController(text: widget.existing?.notes ?? '');

  @override
  void dispose() {
    _name.dispose();
    _company.dispose();
    _phone.dispose();
    _email.dispose();
    _notes.dispose();
    super.dispose();
  }

  Widget _field(String key, TextEditingController c, String label, {TextInputType? type, int lines = 1}) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: TextField(key: Key(key), controller: c, keyboardType: type, minLines: lines, maxLines: lines + 2, decoration: InputDecoration(labelText: label, border: const OutlineInputBorder())),
      );

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existing == null ? tr('crm.newCustomer') : tr('crm.editCustomer')),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
          _field('cust-name', _name, tr('crm.name')),
          _field('cust-company', _company, tr('crm.company')),
          _field('cust-phone', _phone, tr('crm.phone'), type: TextInputType.phone),
          _field('cust-email', _email, tr('crm.email'), type: TextInputType.emailAddress),
          _field('cust-notes', _notes, tr('crm.notes'), lines: 2),
        ]),
      ),
      actions: <Widget>[
        TextButton(key: const Key('cust-cancel'), onPressed: () => Navigator.of(context).pop(), child: Text(tr('common.cancel'))),
        FilledButton(key: const Key('cust-save'), onPressed: () => Navigator.of(context).pop((name: _name.text, company: _company.text, email: _email.text, phone: _phone.text, notes: _notes.text)), child: Text(tr('common.save'))),
      ],
    );
  }
}

typedef OpportunityFields = ({String title, String stage, String value});

/// A new opportunity: title, stage and (optional) value. The site refuses a value to a person without the prices permission and says so.
Future<OpportunityFields?> askOpportunity(BuildContext context) {
  return showDialog<OpportunityFields>(context: context, builder: (context) => const _OpportunityDialog());
}

class _OpportunityDialog extends StatefulWidget {
  const _OpportunityDialog();

  @override
  State<_OpportunityDialog> createState() => _OpportunityDialogState();
}

class _OpportunityDialogState extends State<_OpportunityDialog> {
  final TextEditingController _title = TextEditingController();
  final TextEditingController _value = TextEditingController();
  String _stage = 'LEAD';

  @override
  void dispose() {
    _title.dispose();
    _value.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(tr('crm.newOpportunity')),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: <Widget>[
          Padding(padding: const EdgeInsets.only(bottom: 8), child: TextField(key: const Key('opp-title'), controller: _title, decoration: InputDecoration(labelText: tr('crm.title'), border: const OutlineInputBorder()))),
          Padding(padding: const EdgeInsets.only(bottom: 8), child: TextField(key: const Key('opp-value'), controller: _value, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: tr('crm.value'), border: const OutlineInputBorder()))),
          Wrap(spacing: 6, children: <Widget>[for (final s in opportunityStages) ChoiceChip(key: Key('opp-stage-$s'), label: Text(tr(stageWord(s))), selected: _stage == s, onSelected: (_) => setState(() => _stage = s))]),
        ]),
      ),
      actions: <Widget>[
        TextButton(key: const Key('opp-cancel'), onPressed: () => Navigator.of(context).pop(), child: Text(tr('common.cancel'))),
        FilledButton(key: const Key('opp-save'), onPressed: () => Navigator.of(context).pop((title: _title.text, stage: _stage, value: _value.text)), child: Text(tr('common.add'))),
      ],
    );
  }
}

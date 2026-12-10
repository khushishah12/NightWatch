/// Roles supported within the NightWatch application.
enum UserRole {
  elderly(
    id: 'elderly',
    title: 'Elderly Person',
    headline: 'I want to stay safe.',
    description:
        'Use NightWatch on your phone and stay connected with your family.',
  ),
  family(
    id: 'family',
    title: 'Family Member',
    headline: 'I want to monitor a loved one.',
    description:
        'Stay informed about your loved one\'s safety and receive important alerts.',
  );

  const UserRole({
    required this.id,
    required this.title,
    required this.headline,
    required this.description,
  });

  final String id;
  final String title;
  final String headline;
  final String description;

  static UserRole? fromId(String? value) {
    if (value == null) return null;
    for (final role in UserRole.values) {
      if (role.id == value) return role;
    }
    return null;
  }
}

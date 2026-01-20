class CreateGroupPayload {
  final int tournamentId;
  final String groupName;
  final String rawEmails;

  CreateGroupPayload({
    required this.tournamentId,
    required this.groupName,
    required this.rawEmails,
  });
}
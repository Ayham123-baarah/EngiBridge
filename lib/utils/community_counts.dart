String _arabicCount(int count, String one, String two, String many, String other) {
  if (count == 1) return one;
  if (count == 2) return two;
  return '$count ${count >= 3 && count <= 10 ? many : other}';
}

String communityCommentCount(int count, {bool arabic = false}) => arabic
    ? _arabicCount(count, 'تعليق واحد', 'تعليقان', 'تعليقات', 'تعليق')
    : '$count ${count == 1 ? 'comment' : 'comments'}';

String communityReactionSummary(int reactions, int? people, {bool arabic = false}) {
  if (reactions == 0) return arabic ? 'لا توجد تفاعلات بعد' : 'No reactions yet';
  final reactionText = arabic
      ? _arabicCount(reactions, 'تفاعل واحد', 'تفاعلان', 'تفاعلات', 'تفاعل')
      : '$reactions ${reactions == 1 ? 'reaction' : 'reactions'}';
  if (people == null || people == 0) return reactionText;
  final peopleText = arabic
      ? _arabicCount(people, 'شخص واحد', 'شخصان', 'أشخاص', 'شخص')
      : '$people ${people == 1 ? 'person' : 'people'} reacted';
  return '$peopleText · $reactionText';
}

String communityLikeCount(int count,{bool arabic=false}) => count==0 ? (arabic?'لا توجد إعجابات بعد':'No likes yet') : arabic ? _arabicCount(count,'إعجاب واحد','إعجابان','إعجابات','إعجاب') : '$count ${count==1?'like':'likes'}';

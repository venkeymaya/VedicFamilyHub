import 'package:flutter_test/flutter_test.dart';
import 'package:vedic_family_hub/models/member.dart';
import 'package:vedic_family_hub/screens/family_tree_screen.dart';

Member m(String id, {String? parent, String? spouse, String? sibling}) => Member(
      id: id,
      name: id,
      relation: '',
      inputMode: InputMode.manual,
      janmaNakshatra: 0,
      parentId: parent,
      spouseId: spouse,
      siblingId: sibling,
    );

int count(TreeUnit u) =>
    1 + (u.spouse != null ? 1 : 0) + u.children.fold(0, (a, c) => a + count(c));

void main() {
  test('couple with two children forms one root', () {
    final roots = buildTree([
      m('grandpa', spouse: 'grandma'),
      m('grandma'),
      m('dad', parent: 'grandpa', spouse: 'mom'),
      m('mom'),
      m('kid1', parent: 'dad'),
      m('kid2', parent: 'mom'), // linked via the other parent
    ]);
    expect(roots.length, 1);
    expect(roots.first.person.id, 'grandpa');
    expect(roots.first.spouse?.id, 'grandma');
    final dad = roots.first.children.single;
    expect(dad.spouse?.id, 'mom');
    expect(dad.children.map((c) => c.person.id).toSet(), {'kid1', 'kid2'});
  });

  test('every member appears exactly once, even with a parent cycle', () {
    final members = [
      m('a', parent: 'b'),
      m('b', parent: 'a'),
      m('c'),
    ];
    final roots = buildTree(members);
    expect(roots.fold(0, (s, r) => s + count(r)), members.length);
  });

  test('unlinked members each become a root', () {
    expect(buildTree([m('x'), m('y')]).length, 2);
  });

  test('sibling inherits parentId to appear under the same parent', () {
    final roots = buildTree([
      m('appa'),
      m('bro', parent: 'appa'),
      m('sis', sibling: 'bro'),
    ]);
    expect(roots.length, 1);
    expect(roots.first.children.map((c) => c.person.id).toSet(),
        {'bro', 'sis'});
  });
}

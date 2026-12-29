# frozen_string_literal: true

module CollaboratorsHelper
  def same_user?(collaborator)
    collaborator.user == current_user
  end

  def edit_role_user?(collaborator)
    policy(collaborator).edit?
  end

  # Extension seam for Pro multi-org: returns read-only inherited organization
  # memberships for the current organization, or an empty array in CE / downgraded mode.
  def inherited_organization_members
    []
  end

  # Extension seam for Pro multi-org: returns the URL to manage organization members.
  def inherited_organization_members_path
    nil
  end

  # Extension seam for Pro multi-org: returns true when a direct app collaborator
  # does not hold a membership in the current organization.
  def outside_collaborator?(_collaborator)
    false
  end

  # Extension seam for Pro multi-org: returns display label for an inherited
  # organization membership role.
  def inherited_member_role_label(membership)
    t(membership.role, scope: 'settings.preset_role')
  end

  # Extension seam for Pro multi-org: returns grouped user options
  # `[[group_label, [[label, id], ...]], ...]` for the new collaborator form,
  # or nil in CE / downgraded mode.
  def collaborator_grouped_users(_app)
    nil
  end

  # Extension seam for Pro multi-org: whether any selectable user candidates exist.
  def collaborator_candidates_present?(app)
    User.avaiables(app.collaborator_user_ids).present?
  end

  # Extension seam for Pro multi-org: returns assignable collaborator roles for
  # the given collaborator (filters out non-elevating roles in edit mode).
  def collaborator_roles_for(_collaborator)
    collaborator_roles
  end
end

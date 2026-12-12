using CrestCore.Application;

namespace CrestCore.Contracts;

/// Lets agents ask Crest to fill a saved password into a page's sign-in form
/// in `SpaceId` and every Space of its group, which browse with one session,
/// or stops them. Crest fills it itself, once the person agrees, so an agent
/// never reads the password. Refused with `AgentSpaceUnavailable` for a Space
/// agents don't reach, and with `AgentScriptsOrSignIn` while agents may run
/// scripts in the group's pages.
public sealed record SetAgentPasswordFill(Guid SpaceId, bool FillsPasswords) : AgentIntent {
    #region Actions - Device

    internal override void Apply(Device device, DeviceTurn turn) {
        var group = device.AgentGroup(SpaceId);
        device.ReviseAgents(turn.Changes, preferences => preferences.SigningIn(SpaceId, group, FillsPasswords));
    }

    #endregion
}

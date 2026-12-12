import {
    LibraryLayout,
    type UtilityListAnswer,
    type UtilityListAnswerVisitor,
    type UtilityListEmpty,
    type UtilityListSections,
    UtilitySurface,
    visitUtilityListAnswer,
} from "@crest/contracts";

import LibrarySectionGrid from "./Library/LibrarySectionGrid.svelte";
import LibraryTimeline from "./Library/LibraryTimeline.svelte";
import UtilityListEmptyState from "./UtilityListEmptyState.svelte";
import type { UtilityListModel } from "./UtilityListModel.svelte";
import UtilityListSectionList from "./UtilityListSectionList.svelte";
import { UtilityView } from "./UtilityView";

/**
 * Chooses what a utility list draws below its toolbar through the core's
 * `UtilityListAnswerVisitor`, as the Mac's `BrowserUtilityListPresentation`
 * does: its rows or tiles in sections, as the person lays it out, or what it
 * says when it lists none.
 */
export class UtilityAnswerView implements UtilityListAnswerVisitor<UtilityView> {
    // #region Variables

    private readonly list: UtilityListModel;

    // #endregion

    // #region Constructors

    public constructor(list: UtilityListModel) {
        this.list = list;
    }

    // #endregion

    // #region Actions - Answers

    /** The component that draws `answer`, with its props. */
    public of(answer: UtilityListAnswer): UtilityView {
        return visitUtilityListAnswer(answer, this);
    }

    public utilityListSections(answer: UtilityListSections): UtilityView {
        if (answer.surface.gathersLists || answer.surface === UtilitySurface.history)
            return UtilityView.of(LibraryTimeline, { answer, list: this.list });
        if (this.list.layout === LibraryLayout.grid)
            return UtilityView.of(LibrarySectionGrid, { answer, list: this.list });
        return UtilityView.of(UtilityListSectionList, { answer, list: this.list });
    }

    public utilityListEmpty(empty: UtilityListEmpty): UtilityView {
        return UtilityView.of(UtilityListEmptyState, { empty, list: this.list });
    }

    // #endregion
}

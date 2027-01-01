import AufblickCore
import Foundation

extension Offer {
    /// An idea in the user's language, or a to-do or habit as the user wrote it.
    var title: String {
        switch self {
        case .idea(let idea): String(localized: idea.title)
        case .toDo(_, let text), .habit(_, let text): text
        }
    }
}

extension IdeaID {
    /// What to do, as a short offer.
    var title: LocalizedStringResource {
        switch self {
        case .freshAir: .ideaFreshAirTitle
        case .pushUps: .ideaPushUpsTitle
        case .drinkWater: .ideaDrinkWaterTitle
        case .slowBreaths: .ideaSlowBreathsTitle
        case .goToSleep: .ideaGoToSleepTitle
        case .phoneAway: .ideaPhoneAwayTitle
        case .writeToDo: .ideaWriteToDoTitle
        case .planTomorrow: .ideaPlanTomorrowTitle
        case .sendMessage: .ideaSendMessageTitle
        case .callSomeone: .ideaCallSomeoneTitle
        case .makePlans: .ideaMakePlansTitle
        case .proudOf: .ideaProudOfTitle
        case .threeWins: .ideaThreeWinsTitle
        case .personalProject: .ideaPersonalProjectTitle
        case .workOut: .ideaWorkOutTitle
        case .run: .ideaRunTitle
        case .readPages: .ideaReadPagesTitle
        case .readingNote: .ideaReadingNoteTitle
        case .practiceMusic: .ideaPracticeMusicTitle
        case .newMusic: .ideaNewMusicTitle
        case .techTutorial: .ideaTechTutorialTitle
        case .cookSomethingNew: .ideaCookSomethingNewTitle
        case .cookAbroad: .ideaCookAbroadTitle
        case .createSomething: .ideaCreateSomethingTitle
        case .sketch: .ideaSketchTitle
        case .timeOutdoors: .ideaTimeOutdoorsTitle
        case .photoOutside: .ideaPhotoOutsideTitle
        case .getTogether: .ideaGetTogetherTitle
        case .groupActivity: .ideaGroupActivityTitle
        case .tidyUp: .ideaTidyUpTitle
        case .laundry: .ideaLaundryTitle
        case .dishes: .ideaDishesTitle
        case .cleanSurface: .ideaCleanSurfaceTitle
        case .trash: .ideaTrashTitle
        case .declutter: .ideaDeclutterTitle
        case .stretch: .ideaStretchTitle
        case .balance: .ideaBalanceTitle
        case .hum: .ideaHumTitle
        case .randomPage: .ideaRandomPageTitle
        case .childhoodStory: .ideaChildhoodStoryTitle
        case .lookFar: .ideaLookFarTitle
        case .listenOutside: .ideaListenOutsideTitle
        case .deleteApp: .ideaDeleteAppTitle
        case .howItWorks: .ideaHowItWorksTitle
        case .smellSpices: .ideaSmellSpicesTitle
        case .inventPizza: .ideaInventPizzaTitle
        case .shadesOfBlue: .ideaShadesOfBlueTitle
        case .palmDrawing: .ideaPalmDrawingTitle
        }
    }

    /// One sentence on why it can be worth it.
    var reason: LocalizedStringResource {
        switch self {
        case .freshAir: .ideaFreshAirReason
        case .pushUps: .ideaPushUpsReason
        case .drinkWater: .ideaDrinkWaterReason
        case .slowBreaths: .ideaSlowBreathsReason
        case .goToSleep: .ideaGoToSleepReason
        case .phoneAway: .ideaPhoneAwayReason
        case .writeToDo: .ideaWriteToDoReason
        case .planTomorrow: .ideaPlanTomorrowReason
        case .sendMessage: .ideaSendMessageReason
        case .callSomeone: .ideaCallSomeoneReason
        case .makePlans: .ideaMakePlansReason
        case .proudOf: .ideaProudOfReason
        case .threeWins: .ideaThreeWinsReason
        case .personalProject: .ideaPersonalProjectReason
        case .workOut: .ideaWorkOutReason
        case .run: .ideaRunReason
        case .readPages: .ideaReadPagesReason
        case .readingNote: .ideaReadingNoteReason
        case .practiceMusic: .ideaPracticeMusicReason
        case .newMusic: .ideaNewMusicReason
        case .techTutorial: .ideaTechTutorialReason
        case .cookSomethingNew: .ideaCookSomethingNewReason
        case .cookAbroad: .ideaCookAbroadReason
        case .createSomething: .ideaCreateSomethingReason
        case .sketch: .ideaSketchReason
        case .timeOutdoors: .ideaTimeOutdoorsReason
        case .photoOutside: .ideaPhotoOutsideReason
        case .getTogether: .ideaGetTogetherReason
        case .groupActivity: .ideaGroupActivityReason
        case .tidyUp: .ideaTidyUpReason
        case .laundry: .ideaLaundryReason
        case .dishes: .ideaDishesReason
        case .cleanSurface: .ideaCleanSurfaceReason
        case .trash: .ideaTrashReason
        case .declutter: .ideaDeclutterReason
        case .stretch: .ideaStretchReason
        case .balance: .ideaBalanceReason
        case .hum: .ideaHumReason
        case .randomPage: .ideaRandomPageReason
        case .childhoodStory: .ideaChildhoodStoryReason
        case .lookFar: .ideaLookFarReason
        case .listenOutside: .ideaListenOutsideReason
        case .deleteApp: .ideaDeleteAppReason
        case .howItWorks: .ideaHowItWorksReason
        case .smellSpices: .ideaSmellSpicesReason
        case .inventPizza: .ideaInventPizzaReason
        case .shadesOfBlue: .ideaShadesOfBlueReason
        case .palmDrawing: .ideaPalmDrawingReason
        }
    }
}

import * as admin from "firebase-admin";

admin.initializeApp();

export {onBallWrite} from "./triggers/onBallWrite";
export {onMatchWrite} from "./triggers/onMatchWrite";
export {onPaymentWrite} from "./triggers/onPaymentWrite";
export {onUserCreate} from "./triggers/onUserCreate";

export {generateReport} from "./callable/generateReport";
export {settleBet} from "./callable/settleBet";
export {setUserRole} from "./callable/setUserRole";

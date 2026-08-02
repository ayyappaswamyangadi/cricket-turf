import * as admin from "firebase-admin";

admin.initializeApp();

export {onBallWrite} from "./triggers/onBallWrite";
export {onMatchWrite} from "./triggers/onMatchWrite";
export {onPaymentWrite} from "./triggers/onPaymentWrite";
// onUserCreate lives in the separate `auth-triggers` codebase — see
// firebase/auth-triggers/package.json's doc comment for why.

export {generateReport} from "./callable/generateReport";
export {settleBet} from "./callable/settleBet";
export {setUserRole} from "./callable/setUserRole";
export {deleteUserAccount} from "./callable/deleteUserAccount";
export {deleteMatch} from "./callable/deleteMatch";
export {requestOtp} from "./callable/requestOtp";
export {verifyOtp} from "./callable/verifyOtp";

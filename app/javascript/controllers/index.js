// Register every Stimulus controller here (esbuild bundles this file; there
// is no import map, so new controllers must be added by hand).

import { application } from "./application"

import ColorPickerController from "./color_picker_controller"
application.register("color-picker", ColorPickerController)

import PopoverFormController from "./popover_form_controller"
application.register("popover-form", PopoverFormController)

import ClipboardController from "./clipboard_controller"
application.register("clipboard", ClipboardController)

import MenuController from "./menu_controller"
application.register("menu", MenuController)

import ToastController from "./toast_controller"
application.register("toast", ToastController)

import PhotoUploadController from "./photo_upload_controller"
application.register("photo-upload", PhotoUploadController)

// passkey-login, passkey-register and passkey-signup, from the hearth_auth gem.
import { registerHearthAuth } from "hearth_auth"
registerHearthAuth(application)

import TabBarController from "./tab_bar_controller"
application.register("tab-bar", TabBarController)

import SortableController from "./sortable_controller"
application.register("sortable", SortableController)

import SnowController from "./snow_controller"
application.register("snow", SnowController)

import BuyerChoiceController from "./buyer_choice_controller"
application.register("buyer-choice", BuyerChoiceController)

import ChangelogController from "./changelog_controller"
application.register("changelog", ChangelogController)

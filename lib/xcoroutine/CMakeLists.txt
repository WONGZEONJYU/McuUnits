McuUnitsAddModule(
    NAME XCoroutine
    INCLUDES_PATH ${CMAKE_CURRENT_SOURCE_DIR}/inc
    LINK_LIB XGlobal XAtomic XMemory XContainer
    FREERTOS ON
)
